"""Isolated audio and brightness commands for OSD integration checks."""
import json
import os
from pathlib import Path
import sys
import time


def main():
    base = Path(os.environ['QS_OSD_TEST_DIR'])
    args = sys.argv[1:]
    mode = args.pop(0)


    def read(name):
        return json.loads((base / (name + '.json')).read_text())


    def write(name, state):
        target = base / (name + '.json')
        temporary = target.with_suffix('.tmp')
        temporary.write_text(json.dumps(state))
        temporary.replace(target)


    if mode == 'pactl':
        if args == ['subscribe']:
            previous = None
            while True:
                current = (base / 'audio.json').stat().st_mtime_ns
                if current != previous:
                    print("Event 'change' on server #1", flush=True)
                    previous = current
                time.sleep(.03)
        elif args[0] == '--format=json':
            state = read('audio')
            if state.get('failRead'):
                print('broken snapshot')
            elif args == ['--format=json', 'info']:
                print(json.dumps(dict(default_sink_name=state['default'], default_source_name=state['defaultSource'])), end='')
            else:
                print(json.dumps(dict(sinks=state['sinks'], sources=state['sources'], sink_inputs=state['inputs'])), end='')
        else:
            state = read('audio')
            if state.get('failWrite'):
                sys.exit(1)
            action, name, value = args
            collection = 'sources' if action.startswith('set-source') else 'sinks'
            item = next(item for item in state[collection] if item['name'] == name)
            if action.endswith('volume'):
                item['volume']['mono']['value_percent'] = value
            elif action.endswith('mute'):
                item['mute'] = not item['mute']
            write('audio', state)
    elif mode == 'brightness':
        action = args[0] if args else 'discover'
        with (base / 'brightness-calls.jsonl').open('a') as log:
            log.write(json.dumps(dict(action=action, time=time.monotonic(), args=args)) + '\n')
        if action == 'watch':
            previous = None
            while True:
                state = [d for d in read('brightness')['displays'] if d['id'].startswith('backlight:')]
                if state != previous:
                    print(json.dumps(dict(backlights=state)), flush=True)
                    previous = state
                time.sleep(.05)
        else:
            state = read('brightness')
            if action in ('discover', 'levels') and state.get('pauseRead'):
                gate = base / 'brightness-read-paused'
                gate.write_text(action)
                while gate.exists():
                    time.sleep(.01)
            if action == 'set':
                if state.get('failWrite'):
                    print(json.dumps(dict(error='Mock write failed')))
                    sys.exit(1)
                item = next(d for d in state['displays'] if d['id'] == args[1])
                item['value'] = int(args[2])
                write('brightness', state)
                print('{"ok":true}')
            elif action in ('levels', 'background'):
                time.sleep(state.get('delay', 0))
                ids = json.loads(args[1])
                print(json.dumps(dict(levels=[d for d in state['displays'] if d['id'] in ids])))
            else:
                print(json.dumps(state))


if __name__ == "__main__":
    main()
