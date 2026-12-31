# Security Policy

ARK-E Mobile stores all data on the device. It has no server component.

## Reporting a vulnerability

If you find a security issue, do not open a public issue. Contact the maintainer directly at hi@mh3n.com with:

- A description of the issue.
- Steps to reproduce it.
- The affected app version and Android version.

You will get a reply as soon as possible. Please give a reasonable amount of time for a fix before you publish details.

## Scope

In scope:

- Archive import and ZIP handling.
- Photo and media path handling.
- Link preview fetching and HTML handling.
- Android manifest permissions and exported components.

Out of scope:

- Vulnerabilities in third-party plugins. Report those upstream.
- Issues that require an already compromised device.

## Permissions

The app requests internet access for link previews. Photos are picked through the system picker, so broad storage permissions are not required.
