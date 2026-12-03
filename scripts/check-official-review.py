#!/usr/bin/env python3
"""Read the pending official-store review for the Nibble package."""

import json
import os
import re
from urllib.error import HTTPError, URLError
from urllib.request import HTTPRedirectHandler, Request, build_opener


PACKAGE = 'community.lazycat.app.nibble'
MAX_RESPONSE = 64 * 1024


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def main():
    token = os.environ.get('LZC_API_TOKEN', '').strip()
    if not token:
        raise SystemExit('LZC_API_TOKEN is required for the authenticated review lookup.')
    if any(char.isspace() for char in token) or not token.isascii():
        raise SystemExit('LZC_API_TOKEN has an invalid format.')
    host = os.environ.get('LZC_API_HOST', '').strip() or 'appstore.api.lazycat.cloud'
    if not re.fullmatch(r'[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+', host):
        raise SystemExit('LZC_API_HOST must be a hostname.')

    request = Request(
        f'https://{host}/sdk/v3/developer/app/{PACKAGE}/review/waiting',
        headers={'X-API-Token': token, 'Accept': 'application/json'},
    )
    try:
        with build_opener(NoRedirect()).open(request, timeout=15) as response:
            data = response.read(MAX_RESPONSE + 1)
            if len(data) > MAX_RESPONSE:
                raise SystemExit('Official review response exceeded the size limit.')
    except HTTPError as error:
        if error.code == 404:
            print(f'{PACKAGE}: no pending official review.')
            return
        raise SystemExit(f'Official review lookup failed (HTTP {error.code}).') from None
    except (URLError, TimeoutError, OSError):
        raise SystemExit('Could not connect to the official review endpoint.') from None

    try:
        payload = json.loads(data)
        if 'errorCode' in payload:
            if payload['errorCode'] != 0:
                raise SystemExit('The official platform rejected the review lookup.')
            payload = payload['data']
        version = payload['version']['name'].strip()
    except (TypeError, KeyError, AttributeError, ValueError):
        raise SystemExit('Invalid official review response.') from None

    if not re.fullmatch(r'v?[0-9]+(?:\.[0-9]+){2}(?:[-+][A-Za-z0-9.+-]+)?', version):
        raise SystemExit('Invalid pending review version.')
    print(f'{PACKAGE}: pending official review for {version}.')


if __name__ == '__main__':
    main()
