#!/usr/bin/env python3
import json, os, pathlib, subprocess, time
# Run every invocation on a private bus so tests never clear desktop history.
import shutil, sys, tempfile
from design_test_support import script_path
from notification_test_support import run_ui_tests
ROOT = pathlib.Path(__file__).resolve().parents[2]
if '--isolated' not in sys.argv:
    run_ui_tests(ROOT)
    subprocess.run([sys.executable, '-m', 'unittest', 'discover', '-s', str(ROOT / 'tests/notifications'), '-v'], check=True)
    with tempfile.TemporaryDirectory(prefix='qs-notifications-test-') as directory:
        child_env = os.environ.copy()
        child_env['QS_NOTIFICATION_TEST_DIR'] = directory
        sys.exit(subprocess.call(['dbus-run-session', '--', sys.executable, __file__, '--isolated'], env=child_env))
BASE = os.environ['QS_NOTIFICATION_TEST_DIR']
for name in ['components', 'modules', 'config', 'services', 'kits']:
    shutil.copytree(ROOT / name, pathlib.Path(BASE) / name)
shutil.copyfile(ROOT / 'tests/notifications/shell.qml', pathlib.Path(BASE) / 'shell.qml')
(pathlib.Path(BASE) / 'scripts').mkdir()
for name in ['focus-notification.py', 'focus-window.sh']:
    shutil.copyfile(script_path(ROOT, name), script_path(pathlib.Path(BASE), name))
mockbin = pathlib.Path(BASE) / 'mockbin'
mockbin.mkdir()
hyprctl = mockbin / 'hyprctl'
hyprctl.write_text("""#!/usr/bin/env python3
import json, os, pathlib, sys
with (pathlib.Path(os.environ['QS_NOTIFICATION_TEST_DIR']) / 'focus-calls.jsonl').open('a') as output:
    output.write(json.dumps(sys.argv[1:]) + '\\n')
window = {'address': '0xabc', 'class': 'Test actions', 'mapped': True, 'focusHistoryID': 0, 'at': [0, 0], 'size': [800, 600]}
print(json.dumps([window] if sys.argv[1] == 'clients' else window) if sys.argv[1] in ['clients', 'activewindow'] else 'ok')
""")
hyprctl.chmod(0o700)

for name, filename in [('config/Theme.qml', 'theme.json'), ('services/notifications/Notifications.qml', 'notifications.json')]:
    path = pathlib.Path(BASE) / name
    path.write_text(path.read_text().replace('Quickshell.statePath("' + filename + '")', json.dumps(BASE + '/' + filename)))
env=os.environ.copy()
env['PATH'] = str(mockbin) + os.pathsep + env.get('PATH', '')
env['QT_QPA_PLATFORM']='offscreen'
env.pop('WAYLAND_DISPLAY', None)
for variable, name in [('XDG_RUNTIME_DIR', 'runtime'), ('XDG_STATE_HOME', 'state'), ('XDG_CACHE_HOME', 'cache')]:
    path = pathlib.Path(BASE) / name
    path.mkdir(parents=True, exist_ok=True, mode=0o700)
    env[variable] = str(path)
def run(*args):
    return subprocess.check_output(args, env=env, text=True, stderr=subprocess.STDOUT).strip()
def ipc(target, method, *args):
    return run('quickshell','ipc','-p',BASE,'call',target,method,*map(str,args))
def state():
    result = ipc('test', 'snapshot')
    try: return json.loads(result)
    except ValueError: raise AssertionError('Invalid snapshot: ' + repr(result))
def notify(title, body='Test notification', timeout=-1, replace=0, urgency='normal', transient=False, app='Quickshell Test', desktop=None):
    args=['notify-send','-p','-a',app,'-i','dialog-information','-t',str(timeout),'-u',urgency]
    if replace: args += ['-r',str(replace)]
    if transient: args += ['-h','boolean:transient:true']
    if desktop: args += ['-h', 'string:desktop-entry:' + desktop]
    return int(run(*args,title,body))
def check(ok,label):
    if not ok: raise AssertionError(label)
    print('PASS:',label,flush=True)
def wait_ready():
    for _ in range(60):
        try:
            if state()['ready']: return
        except Exception: pass
        time.sleep(.1)
    raise RuntimeError('server did not start')
log=open(BASE+'/runtime.log','w')
(pathlib.Path(BASE) / 'notifications.json').write_text(json.dumps(dict(version=1, doNotDisturb=False, entries=[])))
p=subprocess.Popen(['quickshell','-p',BASE,'--no-color'],env=env,stdout=log,stderr=log)
try:
    wait_ready()
    check(not state()['rules']['allowUrgent'] and not state()['rules']['quietHours']['enabled'], 'legacy history loads with quiet rules disabled')
    for edge in ('top', 'right', 'bottom', 'left', ''):
        expected = dict(top=12, right=16, bottom=24, left=16)
        if edge:
            expected[edge] += 71
        if edge == 'top':
            expected['right'] += 8
        check(json.loads(ipc('test', 'insets', edge)) == expected, 'toast insets for ' + (edge or 'hidden bar'))
    for during_close in [False, True]:
        ipc('test', 'openPopup')
        time.sleep(.25)
        check(state()['popupVisible'], 'popup opens with a mapped native window')
        if during_close:
            ipc('test', 'switchWorkspace')
        ipc('test', 'dismissPopup')
        check(not state()['popupOpen'] and not state()['popupVisible'], 'native dismissal clears popup state')
        # Reopen before the 130 ms exit animation could finish on its own.
        ipc('test', 'openPopup')
        time.sleep(.25)
        check(state()['popupOpen'] and state()['popupVisible'], 'popup reopens after interrupted dismissal')
        for _ in range(5):
            ipc('test', 'switchWorkspace')
            ipc('test', 'openPopup')
        time.sleep(.25)
        check(state()['popupOpen'] and state()['popupVisible'], 'rapid workspace close/reopen keeps popup usable')
        ipc('test', 'switchWorkspace')
        time.sleep(.2)
    ipc('test', 'togglePopup')
    time.sleep(.25)
    check(state()['popupOpen'] and state()['popupVisible'], 'toggling opens the popup like a click')
    ipc('test', 'togglePopup')
    check(not state()['popupOpen'], 'toggling again closes it')
    time.sleep(.2)
    ipc('notifications','clear'); ipc('notifications','dnd','false')
    n=notify('Build finished','All checks passed. Your notification center is ready.')
    s=state(); check(len(s['entries'])==1 and s['popups']==1,'receive and show notification')
    key=s['entries'][0]['key']
    notify('Build updated','Replacement stays a single entry.',replace=n)
    time.sleep(.1)
    s=state(); check(len(s['entries'])==1 and s['entries'][0]['summary']=='Build updated' and s['entries'][0]['key']==key,'replace notification in place')
    ipc('notifications','dnd','true')
    notify('Quiet mode','Collected without interrupting you.')
    s=state(); check(s['dnd'] and len(s['entries'])==2 and s['popups']==0,'DND suppresses toasts but retains history')
    ipc('notifications','dnd','false')
    check(state()['popups']==0,'disabling DND does not replay old toasts')
    notify('Short notification',timeout=250)
    time.sleep(.45)
    s=state(); check(s['popups']==0 and len(s['entries'])==3 and s['watchers']==2,'expiry retains snapshot and releases live object')
    notify('Transient',timeout=200,transient=True)
    time.sleep(.4)
    check(len(state()['entries'])==3,'transient notification is not retained')
    n=notify('App closed this')
    run('gdbus','call','--session','--dest','org.freedesktop.Notifications','--object-path','/org/freedesktop/Notifications','--method','org.freedesktop.Notifications.CloseNotification',str(n))
    check(state()['popups']==0 and len(state()['entries'])==4,'client close removes toast and keeps history')
    notify('Critical notification','Needs your attention.',urgency='critical',timeout=200)
    time.sleep(.4)
    check(state()['popups']==1,'critical notification stays until dismissed')
    ipc('test','open')
    check(state()['popups']==0 and all(e['read'] for e in state()['entries']),'opening center marks read and hides toasts')
    notify('While reading history')
    check(state()['popups']==0 and state()['entries'][0]['read'],'open center receives quietly')
    ipc('test','close')
    ipc('notifications','clear')
    for i in range(103): notify('History item '+str(i),timeout=0)
    s=state(); check(len(s['entries'])==100 and s['watchers']==100 and s['popups']==3,'history/live object cap and three-toast limit')
    changes = s['historyChanges']
    ipc('test', 'open')
    s = state()
    check(s['historyChanges'] - changes <= 2 and s['popups'] == 0 and all(e['read'] for e in s['entries']),
          'opening a full history batches read and toast updates')
    changes = s['historyChanges']
    for _ in range(5):
        ipc('test', 'close')
        ipc('test', 'open')
    check(state()['historyChanges'] == changes, 'reopening read history does not rebuild notification cards')
    ipc('test', 'close')
    notify('Dismiss transient on open', timeout=0, transient=True)
    ipc('test', 'open')
    check(not any(e['transient'] for e in state()['entries']), 'opening history expires transient toasts')
    ipc('test', 'close')
    ipc('notifications','clear')
    check(not state()['entries'] and state()['watchers']==0,'clear history releases tracked objects')
    notify('First message', app='Chat', desktop='org.chat.desktop')
    notify('Build complete', app='Editor', desktop='org.editor')
    notify('Second message', app='Chat renamed', desktop='org.chat')
    grouped = state()['groups']
    check(len(grouped) == 2 and grouped[0]['key'] == 'desktop:org.chat' and len(grouped[0]['entries']) == 2, 'desktop identity groups renamed apps newest first')
    ipc('test', 'search', 'build complete')
    check(len(state()['groups']) == 1 and state()['groups'][0]['name'] == 'Editor', 'history search filters app groups')
    ipc('test', 'search', '')
    ipc('test', 'mute', 'desktop:org.chat', 'Chat', 'true')
    check(all(not entry['popup'] for entry in state()['entries'] if entry['desktopEntry'].startswith('org.chat')), 'muting hides existing app banners')
    ipc('test', 'open'); ipc('test', 'close')
    notify('Muted critical', app='Chat', desktop='org.chat', urgency='critical')
    check(state()['popups'] == 0, 'muted apps retain critical messages silently')
    ipc('test', 'mute', 'desktop:org.chat', 'Chat', 'false')
    check(state()['popups'] == 0, 'unmuting an app does not replay old notifications')
    notify('Unmuted message', app='Chat', desktop='org.chat')
    check(state()['popups'] == 1, 'unmuted apps show new notifications again')
    ipc('test', 'mute', 'desktop:org.chat', 'Chat', 'true')
    ipc('notifications', 'dnd', 'true')
    check(ipc('test', 'localReminder', 'quiet-calendar') == 'true' and state()['popups'] == 0, 'local calendar reminders respect DND and enter history')
    ipc('test', 'rules', json.dumps(dict(allowUrgent=True)))
    notify('Urgent allowed', app='Editor', desktop='org.editor', urgency='critical')
    notify('Normal stays quiet', app='Editor', desktop='org.editor')
    notify('Still muted', app='Chat', desktop='org.chat', urgency='critical')
    check(state()['popups'] == 1, 'only critical messages bypass manual DND when allowed')
    ipc('test', 'rules', json.dumps(dict(allowUrgent=False)))
    check(state()['popups'] == 0, 'disabling the urgent exception hides existing critical banners')
    ipc('notifications', 'dnd', 'false')
    notify('Before quiet hours')
    check(state()['popups'] == 1, 'normal banners resume after manual DND')
    ipc('test', 'rules', json.dumps(dict(quietHours=dict(enabled=True, start=0, end=0, days=list(range(7))))))
    notify('During quiet hours')
    check(state()['quietHoursActive'] and state()['popups'] == 0 and not state()['dnd'], 'scheduled quiet hours apply independently of manual DND')
    ipc('test', 'rules', json.dumps(dict(allowUrgent=True)))
    notify('Scheduled urgent exception', urgency='critical')
    check(state()['popups'] == 1, 'urgent exception also applies during scheduled quiet hours')
    ipc('test', 'removeGroup', 'desktop:org.chat')
    check(not any(entry['desktopEntry'].startswith('org.chat') for entry in state()['entries']), 'clear app removes all its history and tracked notifications')
    check(state()['rules']['mutedApps'][0]['key'] == 'desktop:org.chat', 'app mute survives clearing its history')
    ipc('test', 'rules', json.dumps(dict(quietHours=dict(enabled=False))))
    ipc('test', 'open'); ipc('test', 'close')
    check(state()['popups'] == 0, 'ending quiet hours does not replay history')
    ipc('notifications','clear')
    # Exercise a real freedesktop action rather than a mocked QML method.
    monitor=subprocess.Popen(['gdbus','monitor','--session','--dest','org.freedesktop.Notifications','--object-path','/org/freedesktop/Notifications'],env=env,stdout=subprocess.PIPE,text=True)
    time.sleep(.15)
    run('gdbus','call','--session','--dest','org.freedesktop.Notifications','--object-path','/org/freedesktop/Notifications','--method','org.freedesktop.Notifications.Notify','Test actions','0','dialog-information','Ready to open','Action test',"['default', 'Open']","{}",'0')
    s=state(); check(len(s['entries'][0]['actions'])==1,'app actions displayed')
    ipc('test','open')
    ipc('test','invoke',s['entries'][0]['key'],'default')
    time.sleep(.1); monitor.terminate(); out=monitor.communicate(timeout=2)[0]
    check('ActionInvoked' in out and not state()['entries'][0]['actions'],'action callback delivered and stale action removed')
    time.sleep(.5)
    calls = [json.loads(line) for line in pathlib.Path(BASE+'/focus-calls.jsonl').read_text().splitlines()]
    check(any(call[0] == 'dispatch' and 'address:0xabc' in call[1] for call in calls), 'Open focuses the sender through the window-focus helper')
    check(not state()['centerActive'], 'Open closes history before focusing the app')
    ipc('notifications','clear')
    notify('Build finished','All checks passed. Your notification center is ready.')
    time.sleep(.25)
    reload_path = pathlib.Path(BASE+'/shell.qml')
    reload_path.write_text(reload_path.read_text() + '\n// Verify hot reload\n')
    time.sleep(.8)
    check(len(state()['entries'])==1 and state()['watchers']==1 and state()['popups']==0, 'hot reload keeps one history entry and reattaches live notification')
    notify('Auto-hide check')
    ipc('test', 'localReminder', 'calendar-timer')
    ipc('test', 'localReminder', 'calendar-timer')
    check(len(state()['entries']) == 3, 'repeated local reminder IDs do not duplicate history')
    ipc('test', 'hoverLocal', 'calendar-timer', 'true')
    time.sleep(6.2)
    check(state()['popups'] == 1, 'hovering a local reminder keeps its banner visible')
    ipc('test', 'hoverLocal', 'calendar-timer', 'false')
    time.sleep(1.2)
    check(state()['popups']==0 and state()['watchers']==2, 'default timeout hides toast while keeping actions available')
    ipc('notifications','dnd','true')
    notify('Quiet mode enabled','Notifications still arrive here while Do Not Disturb is on.')
    ipc('test', 'rules', json.dumps(dict(quietHours=dict(enabled=False, start=1275, end=435, days=[1, 3, 5]))))
    ipc('test','screenshot'); time.sleep(.4)
    before=state()['entries']; saved_rules=state()['rules']; ipc('test','quit'); p.wait(timeout=3)
    p=subprocess.Popen(['quickshell','-p',BASE,'--no-color'],env=env,stdout=log,stderr=log)
    wait_ready(); s=state()
    check(s['dnd'] and len(s['entries'])==len(before) and s['popups']==0 and s['watchers']==0,'history and DND survive restart without stale actions or replay')
    check(s['rules'] == saved_rules and s['rules']['mutedApps'][0]['key'] == 'desktop:org.chat', 'quiet hours, urgent exception, and app mutes survive restart')
    count = len(s['entries'])
    ipc('test', 'localReminder', 'calendar-timer')
    check(len(state()['entries']) == count and state()['popups'] == 0, 'local reminders remain deduplicated after restart')
    ipc('test','quit'); p.wait(timeout=3)
finally:
    if p.poll() is None: p.terminate(); p.wait(timeout=3)
    log.close()
    output = pathlib.Path(BASE+'/runtime.log').read_text()
    if sys.exc_info()[0]: print(output, file=sys.stderr)
    if 'ERROR' in output or 'TypeError' in output or 'ReferenceError' in output:
        print(output, file=sys.stderr)
        raise AssertionError('runtime log contains errors')
