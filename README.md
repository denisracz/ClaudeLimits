# ClaudeLimits

![ClaudeLimits](docs/heading.png)

Your Claude usage limits in the macOS menu bar: the 5-hour session, the weekly limit, and when each one resets. For one account or several.

<p align="center">
  <img src="docs/menubar-safe.png" width="260" alt="Popover with low usage, shown in green">
  <img src="docs/menubar-warning.png" width="260" alt="Popover with a session warning, shown in orange">
  <img src="docs/menubar-critical.png" width="260" alt="Popover with critical usage, shown in red">
</p>

ClaudeLimits is a fork of [ClaudeMeter](https://github.com/eddmann/ClaudeMeter) by Edd Mann. It is an unofficial tool, not made or endorsed by Anthropic.

## What the fork changes

- Reads reset times with and without fractional seconds. Claude changed the format in December 2026, and ClaudeMeter 1.4.0 stopped updating.
- Works for accounts without a 5-hour limit. The menu bar then shows the weekly limit.
- Asks you to sign in again only when Claude rejects the current session.
- Watches several accounts at once, for example work and private.

## Install

You need macOS 14 or later and the [GitHub CLI](https://cli.github.com):

```bash
gh release download --repo denisracz/ClaudeLimits --pattern '*.zip' --output /tmp/ClaudeLimits.zip --clobber
ditto -x -k /tmp/ClaudeLimits.zip /Applications
open /Applications/ClaudeLimits.app
```

You can also download the ZIP from [Releases](https://github.com/denisracz/ClaudeLimits/releases). The app has no Apple developer certificate, so macOS blocks a browser download at first. Allow it under System Settings > Privacy & Security.

After an update, macOS may ask again whether ClaudeLimits can read its Keychain entry. It is one entry, no matter how many accounts you have.

## Set up

1. Sign in to [claude.ai](https://claude.ai) in your browser and stay signed in. Signing out [disconnects ClaudeLimits](#several-accounts).
2. Open ClaudeLimits and choose **Import from Browser**.

<p align="center">
  <img src="docs/setup-wizard.png" width="380" alt="Setup window with the Import from Browser button">
</p>

Chromium browsers ask for access to their "Safe Storage" Keychain entry, which decrypts the cookies. Safari may need Full Disk Access.

The import adds every account that is signed in to one of your browsers and has usage limits.

If the import fails, paste the session key yourself. Open the browser's developer tools on claude.ai, find the cookies for `https://claude.ai`, and copy the value of `sessionKey`. It starts with `sk-ant-`.

## Several accounts

<p align="center">
  <img src="docs/accounts.png" width="320" alt="Popover with a work and a private account, each with its session and weekly limit">
</p>

> [!IMPORTANT]
> Don't switch accounts by signing out of claude.ai. Signing out ends that session, and ClaudeLimits loses the account within minutes. Use one browser profile per account instead.

1. Click your profile picture in Edge, Chrome or another browser and add a second profile.
2. Sign in to claude.ai there with the second account. Leave the first one signed in.
3. In ClaudeLimits, choose **Settings > Add from Browser**. It reads all profiles and adds the accounts it does not know yet.

Two different browsers work as well, one for each account.

With two or more accounts, the popover shows one card per account with its email address. You can give each account a title in settings; team accounts start with the company name. Alerts begin with the title, or the email address when there is none. **Menu Bar Shows** sets what the icon displays:

- **Selected account**: the one you clicked in the popover
- **Fullest account**: the one closest to its limit
- **All accounts**: side by side, each with its title if it has up to four characters, otherwise with the initial

When a session ends, only that card asks you to sign in again. Sign in to claude.ai in the browser profile of that account and choose **Sign in again**.

## Settings and alerts

Give your accounts a title, pick how often the app checks and which of the six icon styles the menu bar shows. ClaudeLimits warns you at 75% and 90% of the session unless you change the thresholds.

<p align="center">
  <img src="docs/settings-general.png" width="380" alt="General settings with accounts, refresh interval and icon styles">
  <img src="docs/settings-notifications.png" width="380" alt="Notification settings with warning and critical thresholds">
</p>

<p align="center">
  <img src="docs/notifications.png" width="450" alt="Critical and warning notifications from ClaudeLimits">
</p>

## Use the numbers elsewhere

ClaudeLimits writes the current values of the selected account to `~/.claudelimits/usage.json`:

```json
{
  "last_updated": "2026-12-30T07:30:00Z",
  "session_usage": { "reset_at": "2026-12-30T12:00:00Z", "utilization": 29 },
  "weekly_usage": { "reset_at": "2027-01-02T00:00:00Z", "utilization": 45 }
}
```

`session_usage` is missing when your account has no 5-hour limit. `sonnet_usage` is there only when Claude reports a separate Sonnet limit.

For example, to print the session value and fall back to the weekly one:

```bash
jq -r '(.session_usage // .weekly_usage).utilization' ~/.claudelimits/usage.json
```

## Privacy and risk

- The session keys are stored in the macOS Keychain and sent only to claude.ai.
- Email addresses and titles are stored in the app's settings on your Mac, only to label the accounts.
- The usage file is not encrypted. It holds percentages and times, nothing else.
- The app reads Claude's web API with your browser session. Anthropic [does not allow](https://code.claude.com/docs/en/legal-and-compliance) other developers' apps to store Claude session tokens, and this app does. Access can stop working at any time. Use it at your own risk.

## Build

Open `ClaudeLimits.xcodeproj` in Xcode 16 or later and run it.

To publish a version, add it to the top of [CHANGELOG.md](CHANGELOG.md) and run the **Release ClaudeLimits** workflow.

## License

MIT, see [LICENSE](LICENSE).
