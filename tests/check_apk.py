"""Looks into APKs: is a class there twice, and which ad libraries are inside?
    python tests/check_apk.py <apk> [<apk> ...]"""
import struct, sys, zipfile
from collections import Counter

WATCH = ['com/applovin/sdk/AppLovinSdk;', 'com/applovin/mediation/ads/MaxInterstitialAd;', 'com/google/android/gms/ads/MobileAds;',
         'com/google/android/ump/UserMessagingPlatform;', 'com/applovin/mediation/adapters/', 'com/google/ads/mediation/applovin/',
         'com/ironsource/adapters/applovin/', 'com/unity3d/mediation/LevelPlay;', 'com/unity3d/ads/UnityAds;', 'com/facebook/ads/AudienceNetworkAds;']


def classes(d):
    """The classes that a dex file defines (the format is on source.android.com)"""
    u = lambda o: struct.unpack_from('<I', d, o)[0]
    strings, types, n, defs = u(60), u(68), u(96), u(100)
    for i in range(n):
        o = u(strings + 4 * u(types + 4 * u(defs + 32 * i)))
        while d[o] & 0x80: o += 1
        o += 1
        yield d[o:d.index(b'\0', o)].decode('utf-8', 'replace')[1:]


for f in sys.argv[1:]:
    z = zipfile.ZipFile(f); c = Counter()
    for n in z.namelist(): # Meta's library has more in assets/, which it loads by itself: not the game's classes
        if n.endswith('.dex') and '/' not in n: c.update(classes(z.read(n)))
    twice = [k for k, v in c.items() if v > 1]
    print(f'{f}: {len(c)} classes, twice: {len(twice)} {twice[:5]}')
    print('   files twice:', [k for k, v in Counter(z.namelist()).items() if v > 1][:5])
    for w in WATCH: print(f'   {sum(v for k, v in c.items() if k.startswith(w))}  {w}')
