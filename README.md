# org-calendar

A visual, interactive calendar interface for Org mode files in Emacs.

## Features

- **Visual Calendar View** - Beautiful, interactive calendar rendered in your browser  
- **Display Org Events** - Shows SCHEDULED, DEADLINE, and active timestamps from your org files
- **Emphasis Markers** - Visual priority with `!`, `!!`, `!!!` markers (customizable colors)
- **Daily Journal Files** - Click any date to create/open a daily journal file with templates
- **Multi-day Events** - Properly displays events spanning multiple days
- **Live Auto-refresh** - Calendar updates automatically when you save org files
- **Fast Performance** - Persistent disk cache for instant loading (even with 400+ files)
- **Time Ranges** - Shows timed events (e.g., `<2025-01-15 Wed 14:00-16:00>`)

## Installation

### Prerequisites

- **Emacs** 28.1 or later
- **Org mode** 9.7 or later
- **Node.js** 16.x or later (for building the web interface)
- **npm** (comes with Node.js)

### Step 1: Install Required Dependencies

org-calendar requires two Emacs packages: `simple-httpd` and `websocket`.

These will be installed automatically if you use `use-package` with `:straight t` or `:ensure t`.

### Step 2: Install org-calendar

#### Using straight.el (Recommended)

```elisp
;; Add to your init.el

;; Required dependencies
(use-package simple-httpd
  :straight t)

(use-package websocket
  :straight t)

(use-package org-calendar
  :straight (org-calendar
             :type git
             :host github
             :repo "sdyang1729/org-calendar")
  :bind ("C-c d" . org-calendar-open)
  :custom
  ;; REQUIRED: Set your dailies directory
  (org-calendar-dailies-directory "~/org/dailies")

  ;; Optional: Files to display events from
  (org-calendar-org-files '("~/org/todo.org" "~/org/work.org"))

  ;; Optional: Maximum events per day before "more" link
  (org-calendar-day-max-events 3))
```

#### Using package.el

(For future reference) If org-calendar is available on MELPA (Check availability. It is not available at the moment.):

```elisp
(use-package org-calendar
  :ensure t
  :bind ("C-c d" . org-calendar-open)
  :custom
  (org-calendar-dailies-directory "~/org/dailies"))
```

#### Manual Installation

1. Clone the repository:
   ```bash
   git clone https://github.com/username/org-calendar.git ~/.emacs.d/org-calendar
   ```

2. Add to your init.el:
   ```elisp
   (add-to-list 'load-path "~/.emacs.d/org-calendar")
   (require 'org-calendar)
   (setq org-calendar-dailies-directory "~/org/dailies")
   (global-set-key (kbd "C-c d") 'org-calendar-open)
   ```

### Step 3: Build the Web Interface

**IMPORTANT**: You must build the Next.js/React frontend before org-calendar will work.

#### For straight.el users:

```bash
cd ~/.emacs.d/straight/repos/org-calendar
npm install
npm run build
```

#### For manual installation:

```bash
cd ~/.emacs.d/org-calendar
npm install
npm run build
```

#### What this does:
- `npm install` - Downloads all Node.js dependencies for the calendar UI
- `npm run build` - Compiles the Next.js application into static files in the `out/` directory
- The build process typically takes 30-60 seconds

#### Troubleshooting npm build:
- If `npm install` fails, make sure you have Node.js 16.x or later: `node --version`
- If `npm run build` fails, try deleting `node_modules/` and `.next/` directories and run `npm install` again
- On Windows, you may need to run the commands in an administrator terminal

### Step 4: (Optional) Install org-expand-periodic-events

For expanding date ranges like `<2026-01-06>--<2026-01-08>`:

1. Clone the package (or use straight.el):
   ```bash
   git clone https://github.com/sdyang1729/org-expand-periodic-events.git ~/.emacs.d/org-expand-periodic-events
   ```

2. Configure in your init.el:
   ```elisp
   (use-package org-calendar
     ...
     :custom
     (org-calendar-expand-periodic-events-directory "~/.emacs.d/org-expand-periodic-events"))
   ```

### Step 5: Verify Installation

1. Restart Emacs or reload your configuration
2. Run `M-x org-calendar-open` (or press `C-c d`)
3. Your browser should open showing the calendar
4. Click on any date to create/open a daily journal file

### Complete Configuration Example

See `example-init-org-calendar.el` in the repository for comprehensive examples including:
- Basic setup
- Korean locale configuration
- Custom emphasis markers
- Holiday configuration
- Custom templates
- And more!

## Usage

### Basic Usage

1. **Open the calendar**: `M-x org-calendar-open` (or your keybinding)
2. **View events**: All scheduled items, deadlines, and timestamps appear automatically
3. **Click an event**: Opens the source org file at that entry
4. **Click a date**: Creates/opens a daily journal file for that date

### Configuration Examples

#### Minimal Setup

```elisp
(use-package org-calendar
  :bind ("C-c c" . org-calendar-open)
  :custom
  (org-calendar-agenda-files (org-agenda-files)))  ; Use your agenda files
```

#### Daily Journaling Setup

```elisp
(use-package org-calendar
  :bind ("C-c c" . org-calendar-open)
  :custom
  (org-calendar-dailies-directory "~/org/daily/")
  (org-calendar-daily-template
   "#+title: %<%Y-%m-%d %A>\n\n* Morning Review\n\n* Tasks\n\n* Evening Reflection\n"))
```

#### International Template (Korean Example)

```elisp
(org-calendar-daily-template
 "#+title: %<%Y-%m-%d %A>\n* 일정\n* 할일\n* 메모\n")
```

### Emphasis Markers

Add visual priority to your events using emphasis markers:

```org
* !!! High priority meeting
  SCHEDULED: <2025-01-15 Wed>

* !! Important deadline  
  DEADLINE: <2025-01-20 Mon>

* ! Notable event
  <2025-01-25 Sat>
```

## Customization

### Visual Appearance

```elisp
;; Background colors
(setq org-calendar-background-color "#f5f5f5")
(setq org-calendar-calendar-background "#ffffff")
(setq org-calendar-today-background "#fff4e6")

;; Event colors
(setq org-calendar-event-default-color "#3788d8")
```

### Holidays Configuration

org-calendar can display both national holidays and personal holidays.

#### National Holidays

```elisp
;; Auto-detect based on locale setting
(setq org-calendar-national-holidays 'auto)

;; Use Korean holidays
(setq org-calendar-national-holidays 'kr)

;; No national holidays
(setq org-calendar-national-holidays 'none)

;; Custom national holidays
(setq org-calendar-national-holidays
      '(("2026-01-01" . "New Year's Day")
        ("2026-07-04" . "Independence Day")
        ("2026-12-25" . "Christmas Day")))
```

#### Personal Holidays

Create a `holidays.org` file in your dailies directory (or specify a custom path):

```elisp
(setq org-calendar-holidays-file "~/org/holidays.org")
```

Format for `holidays.org` (see documentation in `org-calendar.el` for full examples):

```org
#+title: Personal Holidays

* Annual Holidays
** 2026-01-01 New Year's Day
** 2026-07-04 Independence Day

* Personal Events
** Wedding Anniversary
SCHEDULED: <2026-06-15>

* Important Deadlines
** Tax Filing
DEADLINE: <2026-04-15>
```

### Date Range Expansion

For recurring or multi-day events, you can use date range notation:

```org
* Weekly Meeting
<2026-01-06 Mon 10:00>--<2026-03-31 Mon 10:00 +1w>
```

This requires the `org-expand-periodic-events` package (see Installation Step 4).

### Disconnection Screen Customization

When you close Emacs, a disconnection screen appears in the browser. You can customize its appearance:

```elisp
;; Customize the message text
(setq org-calendar-disconnect-title "Disconnected")
(setq org-calendar-disconnect-message "Emacs has closed the connection.\nYou can safely close this tab.")

;; Choose artwork style
(setq org-calendar-disconnect-art-style 'gradient-circles)  ; Default: Beautiful gradient circles
;; Options:
;;   'gradient-circles - Artistic gradient circles (default)
;;   'rgb-circles      - Red, Green, Blue circles showing light synthesis (white center)
;;   'none             - No artwork, text only

;; International example (Korean):
(setq org-calendar-disconnect-title "연결 끊김")
(setq org-calendar-disconnect-message "Emacs가 연결을 종료했습니다.\n이 탭을 닫으셔도 됩니다.")
```

### More Configuration Examples

For comprehensive configuration examples, see `example-init-org-calendar.el` in the repository, which includes:
- Multiple use-case scenarios
- All available customization options
- Troubleshooting tips
- International configurations

## Troubleshooting

### Events not showing up

- Make sure your org files are in `org-calendar-org-files` or in the dailies directory
- Check that events have proper org timestamps (`SCHEDULED:`, `DEADLINE:`, or active timestamps)
- Try `M-x org-calendar-clear-cache` to rebuild the cache
- Check if `org-calendar-auto-refresh` is enabled (default: t)

### Calendar doesn't open in browser

- Ensure Node.js dependencies are installed: `npm install`
- Build the web interface: `npm run build`
- Check that the build created an `out/` directory
- Verify the HTTP server port (default: 35912) is not blocked by firewall
- Try accessing manually: `http://localhost:35912` in your browser

### org-calendar-open-on-start doesn't work

- This variable only works when `org-calendar-mode` is activated
- If using `:defer t` in use-package, the mode won't start automatically
- Solution: Remove `:defer t` or add `:init (org-calendar-mode 1)` to your config
- See the expanded documentation in `org-calendar.el` for details

### Date range expansion (<date>--<date>) not working

- Install the `org-expand-periodic-events` package
- Configure the directory: `(setq org-calendar-expand-periodic-events-directory "path/to/org-expand-periodic-events")`
- Or add the package directory to your `load-path`

### Emphasis markers (!, !!, !!!) not showing

- Make sure markers are at the start of the headline (after the stars)
- Format: `* !!! Important Event` or `** !! Medium Priority`
- Check that `org-calendar-emphasis-markers` is configured correctly
- For all-day events (without time), emphasis markers are now supported

### Holidays not appearing

- Verify `holidays.org` exists in your dailies directory
- Or set `org-calendar-holidays-file` to the correct path
- Check that dates are in YYYY-MM-DD format
- Make sure `org-calendar-national-holidays` is set correctly
- Refresh the calendar with `M-x org-calendar-open`

### Auto-refresh not working

- Ensure `org-calendar-auto-refresh` is t (default)
- Make sure you're editing files in `org-calendar-org-files` or the dailies directory
- Check that the `after-save-hook` is properly registered

### Build errors

- **ENOENT errors**: Delete `node_modules/` and `.next/` directories, then run `npm install` again
- **TypeScript errors**: Make sure you're using Node.js 16.x or later: `node --version`
- **Permission errors**: On Windows, run commands in administrator terminal
- **Out of memory**: Try `export NODE_OPTIONS=--max-old-space-size=4096` before `npm run build`

For more help, see `example-init-org-calendar.el` for working configurations.

## License

[Add license here]

## Changelog

### Version 1.0.0 (2025)

- Initial release as independent org-mode package
- Removed org-roam dependency
- Added simple template system
- Implemented persistent disk caching
