"""Hands out the signed app, and takes the webhook that says a release is out.

iPadOS fetches the app itself, without signing in anywhere, so the address is the secret: everything is below /<KEY>/.
The webhook is POST /look. Anyone may call it, so it takes nothing from the caller: the signer finds the release by itself.
"""
import hmac
import http.server
import os
import pathlib
import re

KEY, OUT, ASKED = os.environ['KEY'], pathlib.Path('/out'), pathlib.Path('/asked')
TYPES = {'.html': 'text/html; charset=utf-8', '.json': 'application/json', '.plist': 'text/xml; charset=utf-8', '.ipa': 'application/octet-stream'}


class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'
    timeout = 60

    def log_message(self, *_):
        pass

    def say(self, status):
        self.send_response(status)
        self.send_header('Content-Length', '0')
        self.send_header('Connection', 'close')
        self.end_headers()
        self.close_connection = True

    def do_POST(self):
        if self.path != '/look':
            return self.say(404)
        # Put in place whole, so that whatever is called `look` already is never opened or followed.
        fresh = ASKED / f'look.{os.getpid()}.{id(self)}'
        fresh.write_text('')
        os.replace(fresh, ASKED / 'look')
        self.say(202)

    def do_GET(self):
        found = re.fullmatch(r'/([0-9a-f]{64})/(|current\.json|\d+\.\d+\.\d+/app\.(?:plist|ipa))', self.path)
        if not found or not hmac.compare_digest(found[1], KEY):
            return self.say(404)
        path = OUT / (found[2] or 'index.html')
        try:
            file = path.open('rb')
        except OSError:
            return self.say(404)
        with file:
            size = os.fstat(file.fileno()).st_size
            first, last, part = 0, size - 1, re.fullmatch(r'bytes=(\d+)-(\d*)', self.headers.get('Range', ''))
            if part:
                first, last = int(part[1]), min(int(part[2] or last), last)
                if first > last:
                    return self.say(416)
            self.send_response(206 if part else 200)
            self.send_header('Content-Type', TYPES[path.suffix])
            self.send_header('Content-Length', str(last - first + 1))
            self.send_header('Accept-Ranges', 'bytes')
            self.send_header('Cache-Control', 'no-store')
            self.send_header('X-Robots-Tag', 'noindex')
            if part:
                self.send_header('Content-Range', f'bytes {first}-{last}/{size}')
            self.end_headers()
            if self.command == 'HEAD':
                return
            file.seek(first)
            left = last - first + 1
            while left and (piece := file.read(min(left, 1 << 16))):
                self.wfile.write(piece)
                left -= len(piece)

    do_HEAD = do_GET


if __name__ == '__main__':
    http.server.ThreadingHTTPServer(('0.0.0.0', 8080), Handler).serve_forever()
