"""Makes a project to prove that GMAdMediation lives together with other ad libraries in one game:
    python tests/make_project.py <new folder> [admob=<AdMob_gml>] [levelplay=<LevelPlay_gml>] [ump=<GMUMP_gml>] [core=theirs] [Option=Value ...]
admob, levelplay: the project folders of YoYo's GMEXT-AdMob and GMEXT-LevelPlay. Their AppLovin parts come along.
Option=Value: options of GMAdMediation, such as NetUnityAds=True or SdkVersioniOS=13.6.3. Nets=all turns every network on.
The self-test is the same as in the demo; with admob or levelplay, it also calls one function of each. Nothing of YoYo's is
kept in this repository."""
import json, os, re, shutil, sys
sys.dont_write_bytecode = True
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
sys.path.insert(0, os.path.join(ROOT, 'tools'))
from networks import NETWORKS

OUT, ARGS = sys.argv[1], dict(a.split('=', 1) for a in sys.argv[2:])
G = os.path.join(ROOT, 'source', 'GMAdMediation_gml')
if os.path.exists(OUT): sys.exit(OUT + ' exists: give a new folder')
shutil.copytree(G, OUT, ignore=shutil.ignore_patterns('out', 'third_party'))
skip = shutil.ignore_patterns('source', 'docs', 'out', 'third_party')
new = []


def take(root, kind, name):
    dst = os.path.join(OUT, kind, name)
    if os.path.exists(dst): shutil.rmtree(dst)
    shutil.copytree(os.path.join(root, kind, name), dst, ignore=skip)
    yy = os.path.join(dst, name + '.yy')
    s = open(yy, encoding='utf-8').read()
    s = re.sub(r'"copyToTargets"\s*:\s*0,', '"copyToTargets":12,', s, count=1) # YoYo's AppLovin parts come switched off: on for Android and iOS
    s = re.sub(r'"parent"\s*:\s*\{[^}]*\}', '"parent":{"name":"ExtensionCore","path":"folders/ExtensionCore.yy",}', s)
    # saved by a newer GameMaker: the IDE converts it, Igor alone stops with "a file name has not been provided"
    if re.search(r'"\$GMExtension"\s*:\s*"v1"', s):
        s = re.sub(r'"\$GMExtension"\s*:\s*"v1"', '"$GMExtension":""', s)
        s = re.sub(r'(?m)^  "(maccodeinjection|macProps)"\s*:.*\n', '', s) # fields that the older format does not know
    open(yy, 'w', encoding='utf-8', newline='\n').write(s)
    if not name.startswith('ExtensionCore'): new.append((name, f'{kind}/{name}/{name}.yy'))


core = None
if 'admob' in ARGS:
    core = ARGS['admob']
    for e in ('GMAdMob', 'AdMobAppLovin'): take(core, 'extensions', e)
    take(core, 'scripts', 'GMAdMob_API')
if 'levelplay' in ARGS:
    core = ARGS['levelplay']
    for e in ('GMLevelPlay', 'LevelPlay_AppLovin'): take(core, 'extensions', e)
    take(core, 'scripts', 'GMLevelPlay_API')
if 'ump' in ARGS:
    take(ARGS['ump'], 'extensions', 'GMUMP')
    for s in ('GMUMP_API', 'GMUMP_functions', 'GMUMP_decoders', 'GMUMP_saved', 'GMUMP_providers', 'GMUMP_pretend'): take(ARGS['ump'], 'scripts', s)
if ARGS.get('core') == 'theirs':
    take(core, 'extensions', 'ExtensionCore'); take(core, 'scripts', 'ExtensionCore_api')

p = os.path.join(OUT, 'GMAdMediation.yyp'); s = open(p, encoding='utf-8').read()
s = s.replace('"resources":[\n', '"resources":[\n' + ''.join('    {"id":{"name":"%s","path":"%s",},},\n' % r for r in new))
open(p, 'w', encoding='utf-8', newline='\n').write(s)

opts = {k: v for k, v in ARGS.items() if k not in ('admob', 'levelplay', 'ump', 'core', 'Nets')}
if ARGS.get('Nets') == 'all': opts.update({'Net' + n[0]: 'True' for n in NETWORKS})
p = os.path.join(OUT, 'extensions', 'GMAdMediation', 'GMAdMediation.yy'); d = json.load(open(p, encoding='utf-8'))
for k, v in opts.items():
    o = [o for o in d['options'] if o['name'] == k]
    if not o: sys.exit('no option ' + k)
    o[0]['defaultValue'] = v
json.dump(d, open(p, 'w', encoding='utf-8', newline='\n'), indent=2)

checks = ''
if 'admob' in ARGS: checks += '        check("[beside] GMEXT-AdMob answers", is_numeric(admob_consent_get_status()), string(admob_consent_get_status()));\n        admob_initialize(answer("admob"));\n'
if 'levelplay' in ARGS: checks += '        levelplay_init(answer("levelplay"));\n'
if 'ump' in ARGS: checks += '        check("[beside] GMUMP answers", ump_get_sdk_version() != "", ump_get_sdk_version());\n'
if checks:
    p = os.path.join(OUT, 'scripts', 'scr_adm_tests', 'scr_adm_tests.gml'); s = open(p, encoding='utf-8').read()
    a = '    static sdk_steps = function()\n    {\n'; assert s.count(a) == 1
    waits = ' && '.join(f'answered("{n}") > 0' for n in ('admob', 'levelplay') if n in ARGS) or 'true'
    said = ''.join(f'        note($"{n}: {{answered("{n}") > 0 ? first("{n}") : "no answer"}}");\n' for n in ('admob', 'levelplay') if n in ARGS)
    s = s.replace(a, a + f'''        add("[beside] the other extensions", 25, function()
        {{
{checks}            beside_from = current_time;
        }}, function() {{ return current_time > beside_from + 20000 || ({waits}); }});
        add("[beside] their answers", 1, function()
        {{
{said}        }});
''')
    open(p, 'w', encoding='utf-8', newline='\n').write(s)
print('ok', OUT, [n[0] for n in new], opts)
