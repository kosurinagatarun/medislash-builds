import os, re, signal, subprocess, sys, threading, time
platform, device = sys.argv[1], sys.argv[2]
os.makedirs('shots', exist_ok=True)
APP = 'in.medislash.mobile' if platform == 'ios' else 'in.medislash.app'

def sh(*cmd):
    subprocess.run(cmd, check=False)

def ready():
    if platform == 'ios':
        sh('xcrun', 'simctl', 'privacy', device, 'grant', 'location', APP)
        sh('xcrun', 'simctl', 'location', device, 'set', '17.4400,78.3800')
        sh('xcrun', 'simctl', 'status_bar', device, 'override', '--time', '9:41', '--batteryLevel', '100',
           '--batteryState', 'charged', '--cellularBars', '4', '--wifiBars', '3')
    else:
        for p in ('ACCESS_FINE_LOCATION', 'ACCESS_COARSE_LOCATION', 'POST_NOTIFICATIONS'):
            sh('adb', 'shell', 'pm', 'grant', APP, 'android.permission.' + p)
        sh('adb', 'emu', 'geo', 'fix', '78.38', '17.44')
        # The slow emulator launcher puts up "isn't responding" boxes over the app.
        sh('adb', 'shell', 'settings', 'put', 'global', 'hide_error_dialogs', '1')
        sh('adb', 'shell', 'am', 'force-stop', 'com.google.android.apps.nexuslauncher')
        sh('adb', 'shell', 'am', 'start', '-n', APP + '/.MainActivity')

def shot(name):
    path = 'shots/%s.png' % name
    if platform == 'ios':
        sh('xcrun', 'simctl', 'io', device, 'screenshot', path)
    else:
        with open(path, 'wb') as f:
            subprocess.run(['adb', 'exec-out', 'screencap', '-p'], stdout=f, check=False)

def out(*cmd):
    return subprocess.run(cmd, capture_output=True, text=True, check=False).stdout.strip()

def run_ios():
    sh('flutter', 'build', 'ios', '--simulator', '--debug', '-t', 'lib/shots_main.dart')
    sh('xcrun', 'simctl', 'install', device, 'build/ios/iphonesimulator/Runner.app')
    sh('xcrun', 'simctl', 'privacy', device, 'grant', 'location', APP)
    log = os.path.abspath('shots/app-console.txt')
    sh('xcrun', 'simctl', 'launch', '--stdout=' + log, '--stderr=' + log, device, APP)
    data = out('xcrun', 'simctl', 'get_app_container', device, APP, 'data')
    marker = os.path.join(data, 'tmp', 'shot.txt')
    print('container:', data, flush=True)
    last, count, since = '', 0, time.time()
    while time.time() - since < 150:
        time.sleep(1)
        value = open(marker).read() if os.path.exists(marker) else ''
        if not value or value == last:
            continue
        last, since = value, time.time()
        print('marker', value, flush=True)
        if value == 'READY':
            ready()
        elif value == 'END':
            print('screens captured:', count)
            return 0
        else:
            shot(value); count += 1
    shot('zz-stopped-here')
    print('screens captured:', count, '- app stopped reporting', flush=True)
    sh('sh', '-c', 'tail -80 "%s"; ls ~/Library/Logs/DiagnosticReports; cp ~/Library/Logs/DiagnosticReports/Runner* shots/ 2>/dev/null' % log)
    return 1

if platform == 'ios':
    sys.exit(run_ios())

p = subprocess.Popen(['flutter', 'run', '-d', device, '-t', 'lib/shots_main.dart'],
                     stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                     text=True, start_new_session=True)
timer = threading.Timer(1800, lambda: os.killpg(p.pid, signal.SIGKILL))
timer.start()
count, done = 0, False
for line in p.stdout:
    print(line, end='', flush=True)
    if 'SHOT_READY' in line:
        ready()
    m = re.search(r'SHOT_NOW (\S+)', line)
    if m:
        shot(m.group(1)); count += 1
    if 'SHOT_END' in line:
        done = True
        break
timer.cancel()
try:
    os.killpg(p.pid, signal.SIGKILL)
except (PermissionError, ProcessLookupError):
    pass
print('screens captured:', count)
sys.exit(0 if done else 1)
