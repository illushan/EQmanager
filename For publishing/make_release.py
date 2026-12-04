#!/usr/bin/env python3
"""Make an EQmanager release: EQmanager-<version>.zip and latest.json (what Setup > Updates reads).

    python make_release.py --version 1.33 --owner YOUR-GITHUB-NAME [--repo EQmanager] [--source ../EQmanager]
                           [--notes "what changed"] [--out release]

It checks init.lua says that version, leaves out personal*.lua (your own settings), writes the update
address into update-source.txt, warns about words from private-words.txt it finds (your toons' names),
zips the EQmanager folder (paths with /, as tar.exe and every unzip expect) and writes latest.json with
the zip's SHA-256. GitHub's release.yml runs this same script when you push a tag like v1.33.
"""
import argparse, hashlib, json, os, re, shutil, sys, zipfile, datetime

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--version', required=True)
    ap.add_argument('--owner', required=True, help='your GitHub user (or organisation) name')
    ap.add_argument('--repo', default='EQmanager')
    ap.add_argument('--source', default=os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'EQmanager'))
    ap.add_argument('--notes', default='')
    ap.add_argument('--notes-file', default='')
    ap.add_argument('--out', default=os.path.join(os.path.dirname(os.path.abspath(__file__)), 'release'))
    ap.add_argument('--remove', action='append', default=[], help='a file the new version no longer has (path inside EQmanager, e.g. modules/old.lua); repeat for more')
    a = ap.parse_args()
    src = os.path.abspath(a.source)
    init = os.path.join(src, 'init.lua')
    if not os.path.isfile(init): sys.exit('No init.lua in ' + src)
    m = re.search(r"local VERSION = '([^']+)'", open(init, encoding='utf-8', errors='replace').read())
    if not m: sys.exit('init.lua has no "local VERSION = ..." line')
    if m.group(1) != a.version: sys.exit("init.lua says %s, not %s - change VERSION in init.lua first" % (m.group(1), a.version))
    notes = a.notes
    if a.notes_file and os.path.isfile(a.notes_file): notes = open(a.notes_file, encoding='utf-8').read().strip()
    out = os.path.abspath(a.out); os.makedirs(out, exist_ok=True)
    zip_name = 'EQmanager-%s.zip' % a.version
    zip_path = os.path.join(out, zip_name)
    base = 'https://github.com/%s/%s/releases' % (a.owner, a.repo)
    source_line = base + '/latest/download/latest.json'
    # what goes in: everything but personal files and version-control files
    def skip(rel):
        low = rel.replace('\\', '/').lower()
        name = low.rsplit('/', 1)[-1]
        return (name.startswith('personal') and name.endswith('.lua')) or '/.git/' in '/' + low or name in ('thumbs.db', 'desktop.ini')
    words = []
    pw = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'private-words.txt')
    if os.path.isfile(pw):
        words = [w.strip() for w in open(pw, encoding='utf-8') if w.strip() and not w.startswith('#')]
    found = {}
    n = 0
    with zipfile.ZipFile(zip_path, 'w', zipfile.ZIP_DEFLATED) as z:
        for root, dirs, files in os.walk(src):
            dirs[:] = [d for d in dirs if d != '.git']
            for f in sorted(files):
                full = os.path.join(root, f)
                rel = os.path.relpath(full, src).replace(os.sep, '/')
                if skip(rel): continue
                data = open(full, 'rb').read()
                if rel == 'update-source.txt':
                    data = ('# Where EQmanager looks for updates (Setup > Updates).\r\n' + source_line + '\r\n').encode('ascii')
                if words and rel.lower().endswith(('.lua', '.md', '.txt')):
                    text = data.decode('utf-8', errors='replace')
                    for w in words:
                        c = len(re.findall(r'(?<![A-Za-z])' + re.escape(w) + r'(?![a-z])', text, re.I))   # the word itself, not "Illusion" for "illus"
                        if c: found.setdefault(rel, []).append('%s x%d' % (w, c))
                z.writestr('EQmanager/' + rel, data)
                n += 1
        if not any(i.filename == 'EQmanager/update-source.txt' for i in z.infolist()):
            z.writestr('EQmanager/update-source.txt', '# Where EQmanager looks for updates (Setup > Updates).\r\n' + source_line + '\r\n')
    sha = hashlib.sha256(open(zip_path, 'rb').read()).hexdigest()
    manifest = {'name': 'EQmanager', 'version': a.version, 'date': datetime.date.today().isoformat(),
                'zip': '%s/download/v%s/%s' % (base, a.version, zip_name), 'sha256': sha, 'notes': notes}
    if a.remove: manifest['remove'] = [r.replace('\\', '/') for r in a.remove]
    with open(os.path.join(out, 'latest.json'), 'w', encoding='utf-8', newline='\n') as f: json.dump(manifest, f, indent=2)
    print('Made %s (%d files, SHA-256 %s) and latest.json in %s' % (zip_name, n, sha, out))
    print('Players get updates from: ' + source_line)
    if found:
        print('\nWords from private-words.txt in the release (check before you publish):')
        for rel, hits in sorted(found.items()): print('  %s: %s' % (rel, ', '.join(hits)))
    print('\nNext: on GitHub, make a release with the tag v%s and attach %s and latest.json.' % (a.version, zip_name))

if __name__ == '__main__':
    main()
