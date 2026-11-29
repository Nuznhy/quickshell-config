#!/usr/bin/env python3
"""Bounded liquidctl commands and validated cooler capabilities for the shell."""
import argparse
import json
import math
import shutil
import subprocess


TIMEOUT = 8
KRAKEN_CHANNELS = {
    0x2007: ('pump',), 0x2014: ('pump',),
    0x3008: ('pump', 'fan'), 0x300E: ('pump', 'fan'),
}


def command(arguments, structured=True):
    try:
        result = subprocess.run(['liquidctl', *arguments], capture_output=True,
                                text=True, timeout=TIMEOUT, check=False)
    except subprocess.TimeoutExpired as error:
        raise ValueError('liquidctl timed out. Retry after checking the device connection.') from error
    except OSError as error:
        raise ValueError(f'Could not run liquidctl: {error}') from error
    if result.returncode:
        message = result.stderr.strip() or 'liquidctl command failed.'
        if 'permission' in message.lower():
            message += ' Check liquidctl udev rules and normal-user device access.'
        raise ValueError(message[:2000])
    if not structured:
        return None
    try:
        data = json.loads(result.stdout)
        if not isinstance(data, list) or any(not isinstance(item, dict) for item in data):
            raise ValueError()
        return data
    except (ValueError, TypeError) as error:
        raise ValueError('Invalid JSON response from liquidctl.') from error


def identity(device):
    fields = [device['vendor_id'], device['product_id']]
    if device.get('serial_number'):
        fields += ['serial', device['serial_number']]
    else:
        fields += ['address', device.get('bus'), device.get('address')]
    return json.dumps(fields, separators=(',', ':'))


def channels(device):
    names = KRAKEN_CHANNELS.get(device['product_id'], ()) if device['vendor_id'] == 0x1E71 else ()
    return [dict(id=name, label=name.capitalize(), minimum=20 if name == 'pump' else 0,
                 maximum=100) for name in names]


def discover():
    devices = command(['list', '--json'])
    for device in devices:
        if (not isinstance(device.get('vendor_id'), int)
                or not isinstance(device.get('product_id'), int)
                or not isinstance(device.get('description'), str)):
            raise ValueError('Invalid device information from liquidctl.')
    return devices


def resolve(devices, device_id):
    matches = [device for device in devices if identity(device) == device_id]
    if not matches:
        raise ValueError('Selected device disconnected. Reconnect it or select another device.')
    if len(matches) != 1:
        raise ValueError('Device identity is ambiguous; refusing to target multiple devices.')
    return matches[0]


def selector(device):
    args = ['--vendor', hex(device['vendor_id']), '--product', hex(device['product_id'])]
    if device.get('serial_number'):
        args += ['--serial', str(device['serial_number'])]
    elif device.get('bus') and device.get('address'):
        args += ['--bus', str(device['bus']), '--address', str(device['address'])]
    else:
        raise ValueError('Device has no unique serial or bus/address selector.')
    return args


def readings(device):
    response = command([*selector(device), 'status', '--json'])
    if len(response) != 1 or not isinstance(response[0].get('status'), list):
        raise ValueError('Expected status for exactly one liquidctl device.')
    values = response[0]['status']
    for entry in values:
        if (not isinstance(entry, dict) or not isinstance(entry.get('key'), str)
                or not isinstance(entry.get('unit'), str)
                or not isinstance(entry.get('value'), (str, int, float, bool))
                or isinstance(entry['value'], float) and not math.isfinite(entry['value'])):
            raise ValueError('Invalid sensor values from liquidctl.')
    return values


def snapshot(device_id):
    result = dict(devices=[], selectedId=device_id, readings=[], error='')
    try:
        devices = discover()
        # Deduplicate ambiguous identities for the selector; resolve still rejects them.
        result['devices'] = list({identity(d): dict(id=identity(d), name=d['description'],
                                                  channels=channels(d)) for d in devices}.values())
        if not device_id and devices:
            device_id = identity(next((d for d in devices if channels(d)), devices[0]))
            result['selectedId'] = device_id
        if device_id:
            result['readings'] = readings(resolve(devices, device_id))
    except ValueError as error:
        result['error'] = str(error)
    return result


def status(device_id):
    """Read a previously discovered identity without enumerating all devices again."""
    result = dict(selectedId=device_id, readings=[], error='')
    try:
        fields = json.loads(device_id)
        if (not isinstance(fields, list) or len(fields) not in (4, 5)
                or any(type(value) is not int or not 0 <= value <= 0xFFFF for value in fields[:2])):
            raise ValueError('Invalid device identity.')
        device = dict(vendor_id=fields[0], product_id=fields[1])
        if len(fields) == 4 and fields[2] == 'serial' and isinstance(fields[3], str) and fields[3]:
            device['serial_number'] = fields[3]
        elif (len(fields) == 5 and fields[2] == 'address'
              and all(isinstance(value, str) and value for value in fields[3:])):
            device.update(bus=fields[3], address=fields[4])
        else:
            raise ValueError('Invalid device identity.')
        result['readings'] = readings(device)
    except ValueError as error:
        result['error'] = str(error)
    return result


def set_speed(device_id, channel, duty):
    device = resolve(discover(), device_id)
    capability = next((entry for entry in channels(device) if entry['id'] == channel), None)
    if capability is None:
        raise ValueError('Manual speed control is not supported for this device/channel.')
    if type(duty) is not int or not capability['minimum'] <= duty <= capability['maximum']:
        raise ValueError(f"Duty must be an integer from {capability['minimum']} to {capability['maximum']}%.")
    command([*selector(device), 'set', channel, 'speed', str(duty)], structured=False)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='operation', required=True)
    sub.add_parser('probe')
    snapshot_parser = sub.add_parser('snapshot')
    snapshot_parser.add_argument('device_id', nargs='?', default='')
    status_parser = sub.add_parser('status')
    status_parser.add_argument('device_id')
    action = sub.add_parser('set')
    action.add_argument('device_id')
    action.add_argument('channel')
    action.add_argument('duty', type=int)
    args = parser.parse_args()
    result = dict(installed=shutil.which('liquidctl') is not None, error='')
    try:
        if not result['installed']:
            result['error'] = 'Install liquidctl to use the water cooler widget.'
        elif args.operation == 'snapshot':
            result.update(snapshot(args.device_id))
        elif args.operation == 'status':
            result.update(status(args.device_id))
        elif args.operation == 'set':
            set_speed(args.device_id, args.channel, args.duty)
            result['success'] = True
    except ValueError as error:
        result['error'] = str(error)
    print(json.dumps(result, allow_nan=False))


if __name__ == '__main__':
    main()
