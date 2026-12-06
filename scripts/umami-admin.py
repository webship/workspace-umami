"""The admin's password and the users of a project's Umami, through the app's own API, from this machine (Python's
standard library only). The Umami builder of the Webship Workspace copies this file into the project (.webship-umami/)
and runs

    python3 -I umami-admin.py <the app's address> <command>     with its input from the builder, never a command line:

  admin    input: the new admin password. The app seeds its admin as admin / umami: the default password is replaced
           with the new one; when the default no longer signs in and the new one does, it is kept. Says "admin replaced"
           or "admin kept".
  viewer   input: the admin's password, the user's name, its password. Makes the user (role View only), or sets its
           password and role again when it is there. Says "made <name>".
  remove   input: the admin's password, the user's name. Removes the user (never the admin). Says "removed <name>".

The project's address may be DDEV's https with its own certificate: the request does not ask a public authority for it.
"""
import json
import ssl
import sys
import urllib.error
import urllib.request

BASE = sys.argv[1].rstrip('/')
COMMAND = sys.argv[2] if len(sys.argv) > 2 else ''
CONTEXT = ssl.create_default_context()
CONTEXT.check_hostname = False
CONTEXT.verify_mode = ssl.CERT_NONE


def call(method, path, data=None, token=None):
    req = urllib.request.Request(BASE + path, method=method, data=json.dumps(data).encode() if data is not None else None)
    req.add_header('Content-Type', 'application/json')
    req.add_header('User-Agent', 'webship-workspace')
    if token:
        req.add_header('Authorization', f'Bearer {token}')
    try:
        with urllib.request.urlopen(req, timeout=30, context=CONTEXT) as res:
            body = res.read().decode() or '{}'
            return res.status, (json.loads(body) if body.strip().startswith(('{', '[')) else {})
    except urllib.error.HTTPError as e:
        return e.code, {}


def login(username, password):
    status, body = call('POST', '/api/auth/login', {'username': username, 'password': password})
    return body.get('token') if status == 200 else None


def line():
    # The next line that is not empty (a password file may end with a newline of its own).
    for raw in sys.stdin:
        if raw.strip():
            return raw.strip()
    return ''


def main():
    if COMMAND == 'admin':
        password = line()
        if len(password) < 12:
            raise SystemExit('The admin password must be 12 characters or more.')
        token = login('admin', 'umami')
        if token:
            status, _ = call('POST', '/api/me/password', {'currentPassword': 'umami', 'newPassword': password}, token)
            if status != 200 or not login('admin', password):
                raise SystemExit(f'The default admin password could not be replaced (the app answered {status}).')
            print('admin replaced')
        elif login('admin', password):
            print('admin kept')
        else:
            raise SystemExit('The admin signs in neither with the default password nor with the one in its file.')
        return
    admin_password = line()
    name = line()
    if not name or name.lower() == 'admin':
        raise SystemExit('A user\'s name, please (never the admin\'s).')
    token = login('admin', admin_password)
    if not token:
        raise SystemExit('The admin could not sign in with the password in its file.')
    status, body = call('GET', '/api/admin/users?pageSize=500', token=token)
    users = body.get('data', []) if isinstance(body, dict) else []
    found = [u for u in users if str(u.get('username', '')).lower() == name.lower()]
    if COMMAND == 'viewer':
        password = line()
        if len(password) < 12:
            raise SystemExit('The user\'s password must be 12 characters or more.')
        if found:
            status, _ = call('POST', f'/api/users/{found[0]["id"]}', {'username': name, 'password': password, 'role': 'view-only'}, token)
        else:
            status, _ = call('POST', '/api/users', {'username': name, 'password': password, 'role': 'view-only'}, token)
        if status != 200:
            raise SystemExit(f'The user {name} could not be made (the app answered {status}).')
        print(f'made {name}')
    elif COMMAND == 'remove':
        for u in found:
            if u.get('role') == 'admin' and u.get('username') == 'admin':
                continue
            call('DELETE', f'/api/users/{u["id"]}', token=token)
        print(f'removed {name}')
    else:
        raise SystemExit('A command, please: admin, viewer or remove.')


if __name__ == '__main__':
    main()
