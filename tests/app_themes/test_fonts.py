import ast
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'scripts/appearance'))
import system_fonts as fonts


class FontTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.home = Path(self.temp.name)
        self.config = self.home / '.config'
        self.state = self.home / 'state'
        self.settings = {'font-name': 'Old Sans 10', 'monospace-font-name': 'Old Mono 12'}
        self.commands = []
        self.engine = self.new_engine()

    def new_engine(self):
        return fonts.SystemFonts(self.state, self.home, self.config, self.home / 'data', self.run_command,
                                 lambda command: '/bin/' + command)

    def run_command(self, args):
        self.commands.append(args)
        if args[:2] == ['gsettings', 'list-keys']:
            return '\n'.join(self.settings)
        if args[:2] == ['gsettings', 'get']:
            return repr(self.settings[args[3]])
        if args[:2] == ['gsettings', 'set']:
            self.settings[args[3]] = ast.literal_eval(args[4])
        return ''

    def put(self, name, text):
        path = self.config / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)
        return path

    def apply(self, family='Noto Sans', mono='DejaVu Sans Mono', size=12):
        return self.engine.handle({'system': {'family': family, 'size': size},
                                   'monospace': {'family': mono, 'size': size}})

    def test_default_is_read_only(self):
        self.engine.handle({})
        self.assertFalse(self.config.exists())
        self.assertFalse(self.state.exists())
        self.assertEqual(self.commands, [])

    def test_full_validation_precedes_all_writes(self):
        for value in ['bad\nfont', 'bad,font', 'x' * 201, None]:
            with self.subTest(value=value), self.assertRaises(ValueError):
                self.apply(mono=value)
            self.assertFalse(self.config.exists())
        for size in [True, 7, 25, 12.5, '12']:
            with self.subTest(size=size), self.assertRaises(ValueError):
                self.apply(size=size)
            self.assertFalse(self.config.exists())

    def test_repeat_change_restart_and_independent_reset(self):
        gtk = self.put('gtk-3.0/settings.ini', '[Settings]\ngtk-font-name=Original 10\ngtk-theme-name=UserTheme\n')
        kde = self.put('kdeglobals', '[General]\nfont=Original,10,-1,5,50,0,0,0,0,0\nfixed=OriginalMono,10,-1,5,50,0,0,0,0,0\n')
        ghostty = self.put('ghostty/config', 'font-family = "MesloLGS NF"\nfont-size = 16\ntheme = user\n')
        originals = {path: path.read_text() for path in (gtk, kde, ghostty)}
        self.assertTrue(all(r['state'] == 'applied' for r in self.apply()['fonts']))
        first_mtime = gtk.stat().st_mtime_ns
        self.apply()
        self.assertEqual(first_mtime, gtk.stat().st_mtime_ns)
        self.engine = self.new_engine()
        self.apply('DejaVu Sans', 'Liberation Mono', 15)
        self.assertEqual(self.settings['font-name'], 'DejaVu Sans 15')
        self.assertIn('font-size=15', ghostty.read_text())
        self.apply('', 'Liberation Mono', 15)
        self.assertEqual(gtk.read_text(), originals[gtk])
        self.assertEqual(self.settings['font-name'], 'Old Sans 10')
        self.assertIn('fixed=Liberation Mono,15', kde.read_text())
        self.apply('', '')
        for path, original in originals.items():
            # Empty added sections are harmless; only settings owned here restore.
            self.assertEqual(path.read_text().strip().removesuffix('[WM]').strip(), original.strip())
        self.assertEqual(self.settings['monospace-font-name'], 'Old Mono 12')
        self.assertFalse(list((self.config / 'fontconfig/conf.d').glob('*.conf')))
        self.assertEqual(self.engine.state['journals'], {})

    def test_manual_font_edits_survive_apply_and_reset(self):
        gtk = self.put('gtk-3.0/settings.ini', '[Settings]\ngtk-font-name=Original 10\n')
        self.apply()
        gtk.write_text(gtk.read_text().replace('Noto Sans 12', 'Manual 14'))
        self.assertEqual(self.apply('Other Sans')['fonts'][0]['state'], 'error')
        self.assertIn('Manual 14', gtk.read_text())
        self.assertEqual(self.apply('', '')['fonts'][0]['state'], 'error')
        self.assertIn('Manual 14', gtk.read_text())
        self.assertIn('font-system', self.engine.state['journals'])

    def test_manual_desktop_setting_is_preserved(self):
        self.apply()
        self.settings['font-name'] = 'Manual 13'
        self.assertEqual(self.apply('', '')['fonts'][0]['state'], 'error')
        self.assertEqual(self.settings['font-name'], 'Manual 13')

    def test_unrelated_edits_survive_and_portal_is_untouched(self):
        env = self.put('hypr/config/env.lua', 'env("QT_QPA_PLATFORMTHEME", "xdgdesktopportal")\n')
        xml = self.put('fontconfig/fonts.conf', '<fontconfig><description>User hinting</description></fontconfig>\n')
        original_env, original_xml = env.read_text(), xml.read_text()
        self.apply()
        gtk = self.config / 'gtk-3.0/settings.ini'
        gtk.write_text(gtk.read_text() + 'gtk-theme-name=NewUserTheme\n')
        self.apply('', '')
        self.assertIn('gtk-theme-name=NewUserTheme', gtk.read_text())
        self.assertEqual(env.read_text(), original_env)
        self.assertEqual(xml.read_text(), original_xml)
        self.assertFalse((self.config / 'environment.d').exists())

    def test_special_characters_are_data(self):
        family = 'A&B <Sans> "Quote" O\'Neil \\ $(touch nope)'
        self.apply(family, family)
        self.assertEqual(self.settings['font-name'], family + ' 12')
        xml = ET.parse(self.config / 'fontconfig/conf.d/99-quickshell-system-font.conf')
        self.assertEqual(xml.findtext('./alias/prefer/family'), family)
        qt = (self.config / 'qt6ct/qt6ct.conf').read_text().split('general=', 1)[1].splitlines()[0]
        self.assertEqual(json.loads(qt).split(',')[0], family)
        self.engine = self.new_engine()
        self.assertTrue(all(r['state'] == 'off' for r in self.apply('', '')['fonts']))

    def test_missing_optional_tools_do_not_block_defaults(self):
        self.engine.which = lambda command: None
        result = self.apply()
        self.assertTrue(all(r['state'] == 'applied' for r in result['fonts']))
        self.assertFalse((self.config / 'qt6ct').exists())
        self.assertFalse((self.config / 'ghostty').exists())
        self.assertEqual(self.commands, [])

    def test_app_color_sync_and_fonts_restore_independently(self):
        ghostty = self.put('ghostty/config', 'theme=old\nfont-size=16\n')
        self.apply()
        theme = fonts.themes.Themes(self.state, self.home, self.config, self.home / 'data', self.run_command, lambda cmd: None)
        theme.current = 'ghostty'
        theme.field(ghostty, 'theme', 'quickshell-config')
        theme.save()
        self.engine = self.new_engine()
        self.apply('', '')
        self.assertIn('theme=quickshell-config', ghostty.read_text())
        self.assertIn('font-size=16', ghostty.read_text())
        theme = fonts.themes.Themes(self.state, self.home, self.config, self.home / 'data', self.run_command, lambda cmd: None)
        theme.restore('ghostty')
        self.assertEqual(ghostty.read_text(), 'theme=old\nfont-size=16\n')
        self.assertEqual(theme.state['enabled'], [])

    @unittest.skipUnless(shutil.which('fc-match'), 'Fontconfig unavailable')
    def test_fontconfig_resolves_selected_generic(self):
        family = subprocess.check_output(['fc-match', '-f', '%{family[0]}', 'monospace'], text=True)
        conf = self.home / 'test-fonts.conf'
        conf.write_text('<fontconfig><include>/etc/fonts/fonts.conf</include>'
                        + fonts.fontconfig(family, 'sans-serif').split('<fontconfig>')[1])
        output = subprocess.check_output(['fc-match', '-f', '%{family[0]}', 'sans-serif'], text=True,
                                         env=dict(os.environ, FONTCONFIG_FILE=str(conf),
                                                  XDG_CONFIG_HOME=str(self.home)))
        self.assertEqual(output, family)

    @unittest.skipUnless(shutil.which('foot'), 'Foot unavailable')
    def test_foot_configuration_is_accepted_and_restored(self):
        foot = self.put('foot/foot.ini', 'font=monospace:size=9\n[scrollback]\nlines=1000\n')
        original = foot.read_text()
        self.apply()
        result = subprocess.run(['foot', '--check-config', '--config', str(foot)], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.apply('', '')
        self.assertEqual(foot.read_text().strip().removesuffix('[main]').strip(), original.strip())


if __name__ == '__main__':
    unittest.main()
