;;; org-calendar.el --- Visual calendar interface for Org mode -*- lexical-binding: t; -*-

;; Copyright (C) 2025

;; Author:
;; URL: https://github.com/sdyang1729/org-calendar
;; Keywords: calendar org outlines
;; Version: 1.0.0
;; Package-Requires: ((emacs "28.1") (org "9.7") (simple-httpd "1.5.1") (websocket "1.13"))

;; This file is NOT part of GNU Emacs.

;;; Commentary:

;; org-calendar provides a visual calendar interface for Org mode files.
;; It displays scheduled items, deadlines, and timestamps from your org files
;; in an interactive browser-based calendar with support for:
;; - Emphasis markers (!, !!, !!!) for visual priority
;; - Multi-day events and time ranges
;; - Live auto-refresh when files are saved
;; - Click dates to create/open daily journal files
;; - Fast loading with persistent disk cache

;;; Code:


(require 'cl-lib)
(require 'json)
(require 'org)
(require 'org-agenda)


;; Optional dependencies - loaded when needed
(defvar simple-httpd-loaded nil)
(defvar websocket-loaded nil)

;;;; Custom Group

(defgroup org-calendar nil
"Visual calendar interface for Org mode."
:group 'org
:prefix "org-calendar-")

;;;; Port Configuration

(defcustom org-calendar-port 35911
"HTTP port for serving the org-calendar interface."
:group 'org-calendar
:type 'integer)

(defcustom org-calendar-websocket-port 35913
"WebSocket port for real-time communication."
:group 'org-calendar
:type 'integer)

;;;; Path Configuration

(defvar org-calendar-root-dir
(let ((this-file (or load-file-name buffer-file-name)))
	(when this-file
	;; If loaded from straight build dir, find the repos dir instead
	(let ((dir (file-name-directory this-file)))
	    (if (string-match "/straight/build/org-calendar" dir)
		;; Replace /build/ with /repos/ to find the source directory
		(replace-regexp-in-string "/straight/build/" "/straight/repos/" dir)
	    dir))))
"Root directory of org-calendar.")

(defvar org-calendar-app-build-dir
(when org-calendar-root-dir
	(expand-file-name "out" org-calendar-root-dir))
"Directory containing the web build.")

;;;; User Customization

(defcustom org-calendar-agenda-files nil
"List of org agenda files to display in calendar.
If nil, uses `org-agenda-files'."
:group 'org-calendar
:type '(repeat file))

(defcustom org-calendar-dailies-directory nil
"Directory for daily journal files.
When you click a date in the calendar, a file named YYYY-MM-DD.org
will be created in this directory (if it doesn't exist) or opened (if it exists).
If nil, daily file creation is disabled."
:group 'org-calendar
:type '(choice (const nil) directory))

(defcustom org-calendar-daily-template "#+title: %Y-%m-%d %A\n* Schedule\n* Tasks\n* Notes\n"
"Template for new daily files.
Uses `format-time-string' syntax for date formatting.
Default creates an English template with common sections.
Example for other languages:
  \"#+title: %Y-%m-%d %A\\n* 일정\\n* 할일\\n* 메모\\n\""
:group 'org-calendar
:type 'string)

(defcustom org-calendar-daily-templates
  '(("Default" . "#+title: %Y-%m-%d %A\n* Schedule\n* Tasks\n* Notes\n")
    ("Korean" . "#+title: %Y-%m-%d %A\n* 일정\n* 할일\n* 메모\n")
    ("Minimal" . "#+title: %Y-%m-%d %A\n\n"))
  "Alist of named templates for daily files.
Each entry is (NAME . TEMPLATE-STRING).
When creating a new daily file, you can choose which template to use.
Uses `format-time-string' syntax for date formatting in templates."
  :group 'org-calendar
  :type '(alist :key-type string :value-type string))

(defcustom org-calendar-default-template-name nil
  "Name of the default template to use from `org-calendar-daily-templates'.
If nil, uses `org-calendar-daily-template'.
If set to a template name (e.g., \"Korean\"), uses that template automatically.
Available templates are defined in `org-calendar-daily-templates'."
  :group 'org-calendar
  :type '(choice (const :tag "Use org-calendar-daily-template" nil)
                 (string :tag "Template name")))

(defcustom org-calendar-open-on-start nil
"Whether to open browser when starting org-calendar-mode.
If t, automatically opens the calendar in your default browser when
`org-calendar-mode' is activated.

Note: This only takes effect when org-calendar-mode is started.
If you use :defer t in your use-package configuration, the package
won't load until you explicitly call a command like `org-calendar-open'.
To auto-open on Emacs startup, remove :defer t or add:
  :init (org-calendar-mode 1)"
:group 'org-calendar
:type 'boolean)

(defcustom org-calendar-auto-refresh t
"Auto-refresh calendar when org files are saved."
:group 'org-calendar
:type 'boolean)

(defcustom org-calendar-todo-file nil
"File to collect undated TODO items from daily notes.
If nil, defaults to \"~/todo.org\"."
:group 'org-calendar
:type '(choice (const nil) file))

(defcustom org-calendar-expand-periodic-events-directory nil
"Directory containing org-expand-periodic-events package.
If nil, org-calendar will try to require org-expand-periodic-events
from the load-path. If set, this directory will be added to load-path
before requiring org-expand-periodic-events.

This package is used to expand date ranges like <2026-01-06>--<2026-01-08>
into individual event entries for each day in the range."
:group 'org-calendar
:type '(choice (const :tag "Use default load-path" nil)
               (directory :tag "Custom directory")))

(defcustom org-calendar-emphasis-markers
'(("!!!" . (:foreground "red"  :background "yellow"))
  ("!!"  . (:foreground "red"  :background nil))
  ("!"   . (:foreground "blue" :background nil)))
"Alist mapping emphasis markers to color properties."
:group 'org-calendar
:type '(alist :key-type string :value-type plist))

;;;; Visual Customization

(defcustom org-calendar-background-color "#f5f5f5"
  "Background color for the calendar page."
  :group 'org-calendar
  :type 'string)

(defcustom org-calendar-calendar-background "#ffffff"
  "Background color for the calendar grid."
  :group 'org-calendar
  :type 'string)

(defcustom org-calendar-border-color "#ddd"
  "Border color for calendar cells."
  :group 'org-calendar
  :type 'string)

(defcustom org-calendar-header-background "#ffffff"
  "Background color for the calendar header/toolbar."
  :group 'org-calendar
  :type 'string)

(defcustom org-calendar-today-background "#fff4e6"
  "Background color for today's date cell."
  :group 'org-calendar
  :type 'string)

(defcustom org-calendar-weekend-background "#fafafa"
  "Background color for weekend cells."
  :group 'org-calendar
  :type 'string)

(defcustom org-calendar-event-default-color "#3788d8"
  "Default color for events without emphasis."
  :group 'org-calendar
  :type 'string)

(defcustom org-calendar-event-default-text-color "#ffffff"
  "Default text color for events without emphasis."
  :group 'org-calendar
  :type 'string)

(defcustom org-calendar-font-family "-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Oxygen, Ubuntu, Cantarell, sans-serif"
  "Font family for the calendar."
  :group 'org-calendar
  :type 'string)

(defcustom org-calendar-font-size "14px"
  "Base font size for the calendar."
  :group 'org-calendar
  :type 'string)

(defcustom org-calendar-day-max-events 5
  "Maximum number of events to show per day before showing 'more' link."
  :group 'org-calendar
  :type 'integer)

(defcustom org-calendar-locale 'en
  "Locale for calendar interface.
Supported values:
- 'en: English (default)
- 'ko: Korean (한국어)
- 'custom: Use custom translations (see org-calendar-custom-translations)"
  :group 'org-calendar
  :type '(choice (const :tag "English" en)
             (const :tag "Korean (한국어)" ko)
             (const :tag "Custom translations" custom)))

(defcustom org-calendar-custom-translations nil
  "Custom translation alist for locale 'custom.
Format: ((\"key\" . \"translated text\") ...)
Available keys: title, connected, disconnected, refresh, fullscreen,
            events, more, disconnectTitle, disconnectMessage"
  :group 'org-calendar
  :type '(alist :key-type string :value-type string))

(defcustom org-calendar-disconnect-title nil
  "Override disconnect title (overrides locale setting if non-nil).
If nil, uses translation from org-calendar-locale."
  :group 'org-calendar
  :type '(choice (const nil) string))

(defcustom org-calendar-disconnect-message nil
  "Override disconnect message (overrides locale setting if non-nil).
If nil, uses translation from org-calendar-locale."
  :group 'org-calendar
  :type '(choice (const nil) string))

;;;; Translation Dictionaries

(defconst org-calendar-translations
  '((en . (("title" . "Org Calendar")
       ("connected" . "Connected")
       ("disconnected" . "Disconnected")
       ("refresh" . "Refresh")
       ("fullscreen" . "Fullscreen (ESC to exit)")
       ("events" . "events")
       ("more" . "more")
       ("disconnectTitle" . "Disconnected")
       ("disconnectMessage" . "Emacs has closed the connection.\nYou can safely close this tab.")))
(ko . (("title" . "Org 캘린더")
       ("connected" . "연결됨")
       ("disconnected" . "연결 끊김")
       ("refresh" . "새로고침")
       ("fullscreen" . "전체화면 (ESC로 나가기)")
       ("events" . "개 일정")
       ("more" . "개 더보기")
       ("disconnectTitle" . "연결 끊김")
       ("disconnectMessage" . "Emacs가 연결을 종료했습니다.\n이 탭을 닫으셔도 됩니다."))))
  "Built-in translation dictionaries for supported locales.")

(defun org-calendar--get-translation (key)
  "Get translation for KEY based on org-calendar-locale."
  (let* ((locale org-calendar-locale)
     (translations (cond
                   ((eq locale 'custom) org-calendar-custom-translations)
                   (t (alist-get locale org-calendar-translations)))))
(or (alist-get key translations nil nil #'string=)
    ;; Fallback to English if translation not found
    (alist-get key (alist-get 'en org-calendar-translations) nil nil #'string=)
    key)))

(defun org-calendar--get-translations-json ()
  "Get all translations for current locale as JSON-ready alist."
  (let* ((locale org-calendar-locale)
     (translations (cond
                   ((eq locale 'custom) org-calendar-custom-translations)
                   (t (alist-get locale org-calendar-translations))))
     (result nil))
;; Convert to alist with symbols as keys (for JSON)
(dolist (pair translations)
  (push (cons (intern (car pair)) (cdr pair)) result))
(nreverse result)))

;;;; Holiday Support

(defcustom org-calendar-holidays-file nil
  "Path to holidays.org file for private holidays.
If nil, defaults to holidays.org in org-calendar-dailies-directory.

The holidays.org file should contain org headlines with dates specified in
one of three ways:

1. Date in headline title (YYYY-MM-DD Holiday Name):
   * 2026-01-01 New Year's Day
   * 2026-12-25 Christmas

2. Using SCHEDULED property:
   * Wedding Anniversary
   SCHEDULED: <2026-06-15>

3. Using DEADLINE property:
   * Tax Filing Deadline
   DEADLINE: <2026-04-15>

Example holidays.org file:
   #+title: Personal Holidays

   * Annual Holidays
   ** 2026-01-01 New Year's Day
   ** 2026-07-04 Independence Day
   ** 2026-12-25 Christmas

   * Personal Events
   ** Wedding Anniversary
   SCHEDULED: <2026-06-15>
   ** Birthday Party
   SCHEDULED: <2026-03-20>

   * Important Deadlines
   ** Tax Filing
   DEADLINE: <2026-04-15>"
  :group 'org-calendar
  :type '(choice (const nil) file))

(defcustom org-calendar-national-holidays 'auto
  "National holidays to display in calendar.
- 'auto: Automatically detect based on locale
- 'none: No national holidays
- 'kr: Korean national holidays
- Custom list: ((\"YYYY-MM-DD\" . \"Holiday Name\") ...)"
  :group 'org-calendar
  :type '(choice (const :tag "Auto-detect from locale" auto)
             (const :tag "No national holidays" none)
             (const :tag "Korean holidays" kr)
             (alist :tag "Custom holidays" :key-type string :value-type string)))

(defconst org-calendar-korean-holidays
  '(("01-01" . "신정")           ; New Year's Day
("03-01" . "삼일절")         ; Independence Movement Day
("05-05" . "어린이날")       ; Children's Day
("06-06" . "현충일")         ; Memorial Day
("08-15" . "광복절")         ; Liberation Day
("10-03" . "개천절")         ; National Foundation Day
("10-09" . "한글날")         ; Hangeul Day
("12-25" . "성탄절"))        ; Christmas
  "Korean national holidays (fixed dates only).
Format: ((\"MM-DD\" . \"Holiday Name\") ...)")

(defun org-calendar--get-national-holidays (year)
  "Get national holidays for YEAR based on org-calendar-national-holidays setting."
  (let ((setting org-calendar-national-holidays)
    (holidays nil))
(cond
 ((eq setting 'none) nil)
 ((eq setting 'auto)
  ;; Auto-detect based on locale
  (when (eq org-calendar-locale 'ko)
    (org-calendar--get-national-holidays-kr year)))
 ((eq setting 'kr)
  (org-calendar--get-national-holidays-kr year))
 ((listp setting)
  ;; Custom list - filter for the given year
  (mapcar (lambda (h)
            (when (string-prefix-p (number-to-string year) (car h))
              h))
          setting)))))

(defun org-calendar--get-national-holidays-kr (year)
  "Get Korean national holidays for YEAR with full YYYY-MM-DD format."
  (mapcar (lambda (h)
        (cons (format "%d-%s" year (car h)) (cdr h)))
      org-calendar-korean-holidays))

(defun org-calendar--parse-holidays-file ()
  "Parse holidays from org-calendar-holidays-file.
Returns list of ((\"YYYY-MM-DD\" . \"Holiday Name\") ...)."
  (let* ((file (or org-calendar-holidays-file
              (when org-calendar-dailies-directory
                (expand-file-name "holidays.org" org-calendar-dailies-directory))))
     (holidays nil))
(when (and file (file-exists-p file))
  (with-temp-buffer
    (insert-file-contents file)
    (org-mode)
    (org-element-map (org-element-parse-buffer) 'headline
      (lambda (hl)
        (let* ((title (org-element-property :raw-value hl))
               (scheduled (org-element-property :scheduled hl))
               (deadline (org-element-property :deadline hl))
               (date-str nil)
               (name title))
          ;; Try to extract date from SCHEDULED or DEADLINE
          (when scheduled
            (let ((year (org-element-property :year-start scheduled))
                  (month (org-element-property :month-start scheduled))
                  (day (org-element-property :day-start scheduled)))
              (when (and year month day)
                (setq date-str (format "%04d-%02d-%02d" year month day)))))
          (when (and (not date-str) deadline)
            (let ((year (org-element-property :year-start deadline))
                  (month (org-element-property :month-start deadline))
                  (day (org-element-property :day-start deadline)))
              (when (and year month day)
                (setq date-str (format "%04d-%02d-%02d" year month day)))))
          ;; Try to extract date from title (format: YYYY-MM-DD Holiday Name)
          (when (and (not date-str)
                    (string-match "\\([0-9]\\{4\\}-[0-9]\\{2\\}-[0-9]\\{2\\}\\)" title))
            (setq date-str (match-string 1 title))
            (setq name (string-trim (replace-regexp-in-string
                                    "\\([0-9]\\{4\\}-[0-9]\\{2\\}-[0-9]\\{2\\}\\)" "" title))))
          ;; Add to holidays list
          (when date-str
            (push (cons date-str name) holidays))))))
  holidays)))

(defun org-calendar--get-all-holidays ()
  "Get all holidays (national + private) for current year and next year.
National holidays take precedence over private holidays with the same date."
  (let* ((current-year (string-to-number (format-time-string "%Y")))
         (national-current (org-calendar--get-national-holidays current-year))
         (national-next (org-calendar--get-national-holidays (1+ current-year)))
         (national-all (append national-current national-next))
         (private (org-calendar--parse-holidays-file))
         (national-dates (mapcar #'car national-all))
         ;; Filter out private holidays that conflict with national holidays
         (private-filtered (cl-remove-if
                           (lambda (h) (member (car h) national-dates))
                           private))
         (all-holidays (append national-all private-filtered)))
    ;; Remove any remaining duplicates
    (delete-dups all-holidays)))

;;;; Internal State

(defvar org-calendar-ws-socket nil
  "The websocket connection.")

(defvar org-calendar-ws-server nil
  "The websocket server.")

(defvar org-calendar--ping-timer nil
  "Timer for sending periodic pings to verify connection.")

(defvar org-calendar--last-message-time nil
  "Time of last successful message send.")

;;;; Helper Functions

(defun org-calendar--send-ws-message (message-data)
  "Send MESSAGE-DATA via WebSocket without blocking.
Returns nil if send fails or socket is not open."
  (if (not org-calendar-ws-socket)
      (progn
        (message "org-calendar: WebSocket is nil - not connected")
        nil)
    (if (not (websocket-openp org-calendar-ws-socket))
        (progn
          (message "org-calendar: WebSocket is closed - browser may have disconnected")
          (message "org-calendar: HINT: Try M-x org-calendar-reconnect to fix")
          nil)
      (condition-case err
          (with-local-quit  ; Allow C-g to interrupt
            (let* ((json-string (json-encode message-data))
                   (msg-type (alist-get 'type message-data))
                   (preview (if (> (length json-string) 200)
                               (concat (substring json-string 0 200) "...")
                             json-string)))
              (message "org-calendar: Sending WebSocket message type=%s, preview: %s" msg-type preview)
              ;; Send in a way that doesn't block as much
              (websocket-send-text org-calendar-ws-socket json-string)
              (setq org-calendar--last-message-time (current-time))
              (message "org-calendar: WebSocket send completed successfully")
              t))  ; Return t on success
        (error
         (message "org-calendar: WebSocket send error: %s" err)
         (message "org-calendar: HINT: Try M-x org-calendar-reconnect to fix")
         nil)))))

(defun org-calendar--get-daily-file-dates ()
  "Get list of dates that have daily org files.
Returns a list of date strings in YYYY-MM-DD format."
  (let ((dailies-dir org-calendar-dailies-directory)
    (dates '()))
(when (and dailies-dir (file-directory-p dailies-dir))
  (dolist (file (directory-files dailies-dir nil "\\.org$"))
    ;; Extract date from filename (assumes YYYY-MM-DD.org format)
    (when (string-match "^\\([0-9]\\{4\\}-[0-9]\\{2\\}-[0-9]\\{2\\}\\)\\.org$" file)
      (push (match-string 1 file) dates))))
dates))

(defun org-calendar--extract-emphasis (heading)
  "Extract emphasis marker (!, !!, !!!) from HEADING.
Returns the marker string or nil."
  (when (and (stringp heading)
         (string-match "^[ \t]*\\(!!!\\|!!\\|!\\)[ \t]+" heading))
(match-string 1 heading)))

(defun org-calendar--remove-emphasis-markers (text)
  "Remove emphasis markers from TEXT."
  (if (stringp text)
  (replace-regexp-in-string "^[ \t]*\\(!!!\\|!!\\|!\\)[ \t]+" "" text)
text))

(defun org-calendar--extract-source-file (headline)
  "Extract source filename from parent heading with 'From FILENAME.org' pattern.
If found, return FILENAME.org, otherwise return nil."
  (let ((parent (org-element-property :parent headline))
    (source-file nil))
;; Walk up the parent chain looking for "From FILENAME.org" pattern
(while (and parent (not source-file))
  (when (eq (org-element-type parent) 'headline)
    (let ((parent-heading (org-element-property :raw-value parent)))
      (when (string-match "^From \\(.+\\.org\\)$" parent-heading)
        (setq source-file (match-string 1 parent-heading)))))
  (setq parent (org-element-property :parent parent)))
source-file))

(defun org-calendar--parse-timestamp (ts-element)
  "Parse org timestamp element TS-ELEMENT into ISO 8601 format.
Returns plist with :start, :end, :all-day, :is-range."
  (when ts-element
(let* ((raw-value (org-element-property :raw-value ts-element))
       (year-start (org-element-property :year-start ts-element))
       (month-start (org-element-property :month-start ts-element))
       (day-start (org-element-property :day-start ts-element))
       (hour-start (org-element-property :hour-start ts-element))
       (minute-start (org-element-property :minute-start ts-element))
       (year-end (org-element-property :year-end ts-element))
       (month-end (org-element-property :month-end ts-element))
       (day-end (org-element-property :day-end ts-element))
       (hour-end (org-element-property :hour-end ts-element))
       (minute-end (org-element-property :minute-end ts-element))
       ;; Check for PM in the timestamp and adjust hours
       (has-pm (and raw-value (string-match-p "[Pp][Mm]" raw-value)))
       (all-day (not hour-start))
       ;; Only consider it a range if end date is different from start date
       (is-range (and year-end month-end day-end
                     (or (not (= year-start year-end))
                         (not (= month-start month-end))
                         (not (= day-start day-end))))))

  ;; Convert 12-hour time to 24-hour if PM is present
  (when (and hour-start has-pm (< hour-start 12))
    (setq hour-start (+ hour-start 12)))
  (when (and hour-end has-pm (< hour-end 12))
    (setq hour-end (+ hour-end 12)))

  (list :start (format "%04d-%02d-%02d%s"
                      year-start month-start day-start
                      (if hour-start
                          (format "T%02d:%02d:00" hour-start (or minute-start 0))
                        ""))
        :end (when is-range
               ;; FullCalendar uses exclusive end dates, so add 1 day to include the last day
               (let* ((end-time (encode-time 0 (or minute-end 0) (or hour-end 0)
                                             day-end month-end year-end))
                      (end-plus-one (time-add end-time (days-to-time 1)))
                      (decoded (decode-time end-plus-one)))
                 (format "%04d-%02d-%02d%s"
                        (nth 5 decoded) (nth 4 decoded) (nth 3 decoded)
                        (if hour-end
                            (format "T%02d:%02d:00" (nth 2 decoded) (nth 1 decoded))
                          ""))))
        :all-day all-day
        :is-range is-range))))

;;;; Persistent Disk Cache for Performance

(defvar org-calendar--cache-dir
  (expand-file-name "org-calendar-cache/"
                    (or (getenv "XDG_CACHE_HOME")
                        (expand-file-name ".cache" (getenv "HOME"))))
  "Directory for storing persistent cache files.
Uses XDG_CACHE_HOME if set, otherwise uses ~/.cache/")

(defvar org-calendar--cache-file
  (expand-file-name "cache.eld" org-calendar--cache-dir)
  "File path for persistent event cache.")

(defun org-calendar--get-file-mtime (file)
  "Get modification time of FILE as float."
  (when (file-exists-p file)
(float-time (nth 5 (file-attributes file)))))

(defun org-calendar--ensure-cache-dir ()
  "Ensure cache directory exists."
  (unless (file-directory-p org-calendar--cache-dir)
(make-directory org-calendar--cache-dir t)))

(defun org-calendar--load-cache-from-disk ()
  "Load cache from disk. Returns cache data or nil if invalid/missing."
  (when (file-exists-p org-calendar--cache-file)
(condition-case err
    (with-temp-buffer
      (insert-file-contents org-calendar--cache-file)
      (read (current-buffer)))
  (error
   (message "org-calendar: Cache file corrupted, will rebuild: %s" err)
   nil))))

(defun org-calendar--save-cache-to-disk (cache-data)
  "Save CACHE-DATA to disk."
  (org-calendar--ensure-cache-dir)
  (condition-case err
  (with-temp-file org-calendar--cache-file
    (let ((print-length nil)
          (print-level nil))
      (prin1 cache-data (current-buffer))))
(error
 (message "org-calendar: Failed to save cache: %s" err))))

(defun org-calendar--cache-valid-p (cache-data org-files)
  "Check if CACHE-DATA is valid for ORG-FILES.
Returns t if all files in cache match current mtimes."
  (when cache-data
(let ((cached-files (plist-get cache-data :files))
      (all-valid t))
  (dolist (file org-files all-valid)
    (let* ((cached-entry (assoc file cached-files))
           (cached-mtime (when cached-entry (plist-get (cdr cached-entry) :mtime)))
           (current-mtime (org-calendar--get-file-mtime file)))
      (unless (and cached-entry
                  cached-mtime
                  current-mtime
                  (equal cached-mtime current-mtime))
        (setq all-valid nil)))))))

(defun org-calendar-clear-cache ()
  "Rebuild the event cache by clearing it.
Similar to `org-roam-db-sync', this forces a fresh rebuild of the cache
on next calendar load. Use if events aren't updating properly."
  (interactive)
  (when (file-exists-p org-calendar--cache-file)
    (delete-file org-calendar--cache-file)
    (message "org-calendar: Cache file deleted"))
  (message "org-calendar: Cache cleared, will rebuild on next load"))

(defun org-calendar-force-refresh ()
  "Force immediate cache rebuild and browser refresh.
Clears cache, rebuilds from all files, and sends to browser."
  (interactive)
  (message "org-calendar: Force refresh - clearing cache...")
  ;; Delete cache file
  (when (file-exists-p org-calendar--cache-file)
    (delete-file org-calendar--cache-file))
  ;; Send fresh data (will rebuild cache)
  (message "org-calendar: Rebuilding and sending...")
  (org-calendar--send-calendar-data)
  (message "org-calendar: Force refresh complete"))

;; Keep old name as alias for compatibility
(defalias 'org-calendar-db-sync 'org-calendar-clear-cache)

(defun org-calendar--extract-events-cached (org-files begin end)
  "Extract events with incremental disk caching.
Only re-parses files that have changed since last cache."
  (let* ((cache-data (org-calendar--load-cache-from-disk))
         (cached-files (when cache-data (plist-get cache-data :files)))
         (new-cache-files nil)
         (all-events nil)
         (files-parsed 0)
         (files-from-cache 0))

    ;; Process each file: use cache if valid, otherwise re-parse
    (dolist (file org-files)
      (let* ((cached-entry (assoc file cached-files))
             (cached-mtime (when cached-entry (plist-get (cdr cached-entry) :mtime)))
             (current-mtime (org-calendar--get-file-mtime file))
             (cache-valid (and cached-entry
                              cached-mtime
                              current-mtime
                              (equal cached-mtime current-mtime))))

        (if cache-valid
            ;; Use cached data for this file
            (progn
              (setq files-from-cache (1+ files-from-cache))
              (let ((file-events (plist-get (cdr cached-entry) :events)))
                (push (cons file (list :mtime cached-mtime :events file-events))
                      new-cache-files)
                (setq all-events (append all-events file-events))))

          ;; Re-parse this file only
          (setq files-parsed (1+ files-parsed))
          (let ((file-events (org-calendar--extract-events (list file) begin end)))
            (push (cons file (list :mtime current-mtime :events file-events))
                  new-cache-files)
            (setq all-events (append all-events file-events))))))

    ;; Save updated cache to disk
    (org-calendar--save-cache-to-disk
     (list :version 1 :files new-cache-files))

    (message "org-calendar: %d files from cache, %d re-parsed"
             files-from-cache files-parsed)
    all-events))

(defun org-calendar--extract-events (org-files begin end)
  "Extract calendar events from ORG-FILES between BEGIN and END.
Returns list suitable for JSON serialization.
For files in dailies directory, expands periodic events before extraction."
  (let ((events nil)
        (holidays-file-expanded (when org-calendar-holidays-file
                                  (expand-file-name org-calendar-holidays-file)))
        (default-holidays-file (when org-calendar-dailies-directory
                                 (expand-file-name "holidays.org" org-calendar-dailies-directory))))
(dolist (file org-files)
  ;; Skip holidays.org file - it's processed separately for holiday display
  (let* ((file-expanded (expand-file-name file))
         (is-holidays-file (or (and holidays-file-expanded
                                    (string= file-expanded holidays-file-expanded))
                               (and default-holidays-file
                                    (string= file-expanded default-holidays-file)))))
    (when is-holidays-file
      (message "org-calendar: Skipping holidays file: %s" file-expanded))
    (unless is-holidays-file
      (when (and file (file-exists-p file))
      (with-temp-buffer
        (insert-file-contents file)
        ;; Disable LaTeX preview and mode hooks to prevent freezing
        (setq-local org-startup-with-latex-preview nil)
        (delay-mode-hooks (org-mode))

        ;; Expand periodic events for dailies files (silently, without debug messages)
        (when (and org-calendar-dailies-directory
                   (string-prefix-p
                    (expand-file-name org-calendar-dailies-directory)
                    (expand-file-name file))
                   (save-excursion
                     (goto-char (point-min))
                     (re-search-forward "<[^>]+>--<[^>]+>" nil t)))
          (when org-calendar-expand-periodic-events-directory
            (add-to-list 'load-path
                         (expand-file-name org-calendar-expand-periodic-events-directory)))
          (when (require 'org-expand-periodic-events nil t)
            (with-local-quit
              (org-expand-periodic-events-in-buffer))))

      (let ((ast (org-element-parse-buffer)))
        ;; Extract from headlines (SCHEDULED, DEADLINE, CLOSED)
        (org-element-map ast 'headline
          (lambda (headline)
            (let* ((scheduled (org-element-property :scheduled headline))
                   (deadline (org-element-property :deadline headline))
                   (closed (org-element-property :closed headline))
                   (heading-raw (org-element-property :raw-value headline))
                   (todo-state (org-element-property :todo-keyword headline))
                   (tags (org-element-property :tags headline))
                   (priority (org-element-property :priority headline))
                   ;; Check for "From FILENAME.org" pattern in parent headings
                   (source-file (org-calendar--extract-source-file headline))
                   (file-name (or source-file (file-name-nondirectory file)))
                   (emphasis nil))

              (setq emphasis (org-calendar--extract-emphasis heading-raw))
              (setq heading-clean (org-calendar--remove-emphasis-markers heading-raw))

              ;; Process SCHEDULED timestamps
              (when scheduled
                (let ((date-info (org-calendar--parse-timestamp scheduled)))
                  (when date-info
                    (push `((title . ,heading-clean)
                           (start . ,(plist-get date-info :start))
                           (end . ,(plist-get date-info :end))
                           (allDay . ,(if (plist-get date-info :all-day) t :json-false))
                           (emphasis . ,emphasis)
                           (todo . ,todo-state)
                           (tags . ,(or tags []))
                           (priority . ,priority)
                           (file . ,file-name)
                           (type . ,(if (plist-get date-info :is-range) "period" "single")))
                          events))))

              ;; Process DEADLINE timestamps
              (when deadline
                (let ((date-info (org-calendar--parse-timestamp deadline)))
                  (when date-info
                    (push `((title . ,(concat "[DEADLINE] " heading-clean))
                           (start . ,(plist-get date-info :start))
                           (end . ,(plist-get date-info :end))
                           (allDay . ,(if (plist-get date-info :all-day) t :json-false))
                           (emphasis . ,emphasis)
                           (todo . ,todo-state)
                           (tags . ,(or tags []))
                           (priority . ,priority)
                           (file . ,file-name)
                           (type . "deadline"))
                          events))))

              ;; Process CLOSED timestamps
              (when closed
                (let ((date-info (org-calendar--parse-timestamp closed)))
                  (when date-info
                    (push `((title . ,(concat "[CLOSED] " heading-clean))
                           (start . ,(plist-get date-info :start))
                           (end . ,(plist-get date-info :end))
                           (allDay . ,(if (plist-get date-info :all-day) t :json-false))
                           (emphasis . ,emphasis)
                           (todo . ,todo-state)
                           (tags . ,(or tags []))
                           (priority . ,priority)
                           (file . ,file-name)
                           (type . "closed"))
                          events)))))
          nil)

        ;; Also extract plain timestamps (not in planning line)
        (org-element-map ast 'timestamp
          (lambda (ts)
            ;; Only get active timestamps that aren't already captured
            (when (eq (org-element-property :type ts) 'active)
              (let* ((parent (org-element-property :parent ts))
                     ;; Skip if this is a planning timestamp (already handled above)
                     (is-planning (memq (org-element-type parent) '(planning))))
                (unless is-planning
                  ;; Find the headline this timestamp belongs to
                  (let ((headline parent))
                    (while (and headline (not (eq (org-element-type headline) 'headline)))
                      (setq headline (org-element-property :parent headline)))
                    (when headline
                      (let* ((heading-raw (org-element-property :raw-value headline))
                             (heading-clean (org-calendar--remove-emphasis-markers heading-raw))
                             (emphasis (org-calendar--extract-emphasis heading-raw))
                             (todo-state (org-element-property :todo-keyword headline))
                             (tags (org-element-property :tags headline))
                             (priority (org-element-property :priority headline))
                             ;; Check for "From FILENAME.org" pattern in parent headings
                             (source-file (org-calendar--extract-source-file headline))
                             (file-name (or source-file (file-name-nondirectory file)))
                             (date-info (org-calendar--parse-timestamp ts)))
                        (when date-info
                          (push `((title . ,heading-clean)
                                 (start . ,(plist-get date-info :start))
                                 (end . ,(plist-get date-info :end))
                                 (allDay . ,(if (plist-get date-info :all-day) t :json-false))
                                 (emphasis . ,emphasis)
                                 (todo . ,todo-state)
                                 (tags . ,(or tags []))
                                 (priority . ,priority)
                                 (file . ,file-name)
                                 (type . ,(if (plist-get date-info :is-range) "period" "single")))
                                events))))))))))
          nil)))))))
(nreverse events)))

(defun org-calendar--emphasis-colors-to-json ()
  "Convert emphasis marker colors to JSON-friendly format."
  (mapcar
   (lambda (pair)
 (let ((marker (car pair))
       (props (cdr pair)))
   `((marker . ,marker)
     (foreground . ,(plist-get props :foreground))
     (background . ,(plist-get props :background)))))
   org-calendar-emphasis-markers))

(defvar org-calendar--refresh-timer nil
  "Timer for debouncing calendar refresh.")

(defun org-calendar--send-calendar-data ()
  "Extract and send all calendar events via WebSocket.
Runs directly since incremental caching makes it fast."
  (when (and org-calendar-ws-socket
         (websocket-openp org-calendar-ws-socket))
    (let* ((base-files (or org-calendar-agenda-files
                          (org-agenda-files)))
           ;; Add all files from dailies directory if it exists
           (dailies-files (when (and org-calendar-dailies-directory
                                    (file-directory-p org-calendar-dailies-directory))
                           (directory-files org-calendar-dailies-directory t "\\.org$")))
           ;; Combine base files and dailies files, removing duplicates
           ;; (org-files (delete-dups (append base-files dailies-files)))
           (org-files dailies-files)
           (begin nil)
           (end nil)
           (events nil)
           (daily-dates nil))
      ;; Extract events with caching for performance
      (setq events (org-calendar--extract-events-cached org-files begin end))
      ;; Get dates with daily files
      (setq daily-dates (org-calendar--get-daily-file-dates))
      ;; Send to browser
      (let ((result (org-calendar--send-ws-message
                     `((type . "calendar-data")
                       (data . ((events . ,events)
                               (dailyDates . ,daily-dates)))))))
        (if result
            (message "org-calendar: Data sent to browser")
          (message "org-calendar: Failed to send data - WebSocket may be closed"))))))

(defun org-calendar--send-config ()
  "Send configuration to web interface."
  (message "org-calendar: Sending config with dayMaxEvents = %s" org-calendar-day-max-events)
  (let* ((all-holidays (org-calendar--get-all-holidays))
         (holidays-array (vconcat
                          (mapcar (lambda (h) (vector (car h) (cdr h)))
                                  all-holidays))))
    (message "org-calendar: Found %d holidays total" (length all-holidays))
    (dolist (h all-holidays)
      (message "org-calendar: Holiday: %s = %s" (car h) (cdr h)))
    (org-calendar--send-ws-message
     `((type . "config")
      (data . ((dailiesDirectory . ,(or org-calendar-dailies-directory ""))
              (emphasisColors . ,(org-calendar--emphasis-colors-to-json))
              (backgroundColor . ,org-calendar-background-color)
              (calendarBackground . ,org-calendar-calendar-background)
              (borderColor . ,org-calendar-border-color)
              (headerBackground . ,org-calendar-header-background)
              (todayBackground . ,org-calendar-today-background)
              (weekendBackground . ,org-calendar-weekend-background)
              (eventDefaultColor . ,org-calendar-event-default-color)
              (eventDefaultTextColor . ,org-calendar-event-default-text-color)
              (fontFamily . ,org-calendar-font-family)
              (fontSize . ,org-calendar-font-size)
              (dayMaxEvents . ,org-calendar-day-max-events)
              (locale . ,(symbol-name org-calendar-locale))
              (translations . ,(org-calendar--get-translations-json))
              (holidays . ,holidays-array)
              (disconnectTitle . ,(or org-calendar-disconnect-title
                                     (org-calendar--get-translation "disconnectTitle")))
              (disconnectMessage . ,(or org-calendar-disconnect-message
                                       (org-calendar--get-translation "disconnectMessage")))))))) )  ;; Close let and defun

(defun org-calendar--open-file (data)
  "Open org file specified in DATA.
DATA is an alist with 'file key containing filename."
  (let* ((filename (alist-get 'file data))
     (org-files (or org-calendar-agenda-files
                   (org-agenda-files)))
     (dailies-dir org-calendar-dailies-directory)
     (file-path nil))

;; Try to find the file in agenda files
(dolist (file org-files)
  (when (string= (file-name-nondirectory file) filename)
    (setq file-path file)))

;; If not found, try dailies directory
(when (and (not file-path) dailies-dir)
  (let ((daily-path (expand-file-name filename dailies-dir)))
    (when (file-exists-p daily-path)
      (setq file-path daily-path))))

;; Open the file if found
(if file-path
    (progn
      (find-file file-path)
      ;; Raise Emacs frame and give it focus
      (raise-frame)
      (select-frame-set-input-focus (selected-frame)))
  (message "org-calendar: File not found: %s" filename))))

(defun org-calendar--send-initial-data ()
  "Send all initial data to the web interface."
  (org-calendar--send-config)
  (org-calendar--send-calendar-data))


(defun org-calendar--open-daily (data)
  "Open daily note for date in DATA.
DATA is an alist with 'date key in YYYY-MM-DD format."
  (let* ((date-string (alist-get 'date data))
     (dailies-dir org-calendar-dailies-directory)
     (file-path (when dailies-dir
                 (expand-file-name (concat date-string ".org") dailies-dir))))

(when dailies-dir
  (if (file-exists-p file-path)
      ;; File exists - just open it
      (find-file file-path)
    ;; File doesn't exist - create it with template
    (let* ((parsed-time (parse-time-string date-string))
           (year (nth 5 parsed-time))
           (month (nth 4 parsed-time))
           (day (nth 3 parsed-time))
           (time (encode-time 0 0 0 day month year))
           ;; Get template based on config
           (template (if org-calendar-default-template-name
                        ;; Use named template from org-calendar-daily-templates
                        (or (cdr (assoc org-calendar-default-template-name
                                       org-calendar-daily-templates))
                            ;; Fallback if template name not found
                            (progn
                              (message "org-calendar: Template '%s' not found, using default"
                                      org-calendar-default-template-name)
                              org-calendar-daily-template))
                      ;; Use default template
                      org-calendar-daily-template)))

      ;; Create the file with template content
      (with-temp-file file-path
        (insert (format-time-string template time)))

      ;; Open the file
      (find-file file-path)))

  ;; Raise Emacs frame and give it focus
  (raise-frame)
  (select-frame-set-input-focus (selected-frame)))

;; Send confirmation back to browser (non-blocking)
(org-calendar--send-ws-message
 `((type . "daily-opened")
   (data . ((date . ,date-string)))))))

(defun org-calendar--collect-undated-todos ()
  "Collect TODO items without dates from daily file and append to todo file.
Only processes files in `org-calendar-dailies-directory'."
  (when (and (derived-mode-p 'org-mode)
         (buffer-file-name))
(let* ((dailies-dir org-calendar-dailies-directory)
       (current-file (buffer-file-name))
       (todo-file (or org-calendar-todo-file
                     (expand-file-name "~/todo.org"))))
  ;; Only process if this is a daily file
  (when (and dailies-dir
             (string-prefix-p
              (expand-file-name dailies-dir)
              (expand-file-name current-file)))
    (let ((undated-todos '()))
      (save-excursion
        (goto-char (point-min))
        ;; Parse buffer for TODO headlines
        (let ((ast (org-element-parse-buffer)))
          (org-element-map ast 'headline
            (lambda (headline)
              (let* ((todo-keyword (org-element-property :todo-keyword headline))
                     (title (org-element-property :raw-value headline))
                     (scheduled (org-element-property :scheduled headline))
                     (deadline (org-element-property :deadline headline))
                     (has-timestamp nil))
                ;; Check if headline has any active timestamps in its section
                (when (and todo-keyword
                          (not scheduled)
                          (not deadline))
                  ;; Look for active timestamps in the headline section
                  (let ((section (org-element-property :parent headline)))
                    (when section
                      (org-element-map section 'timestamp
                        (lambda (ts)
                          (when (eq (org-element-property :type ts) 'active)
                            (setq has-timestamp t))))))
                  ;; If no timestamp found, add to collection
                  (unless has-timestamp
                    (push (format "** %s %s\n" todo-keyword title) undated-todos))))))))
      ;; Append collected TODOs to todo file if any found
      (when undated-todos
        (with-temp-buffer
          (when (file-exists-p todo-file)
            (insert-file-contents todo-file))
          (goto-char (point-max))
          ;; Add a newline if file doesn't end with one
          (unless (bolp)
            (insert "\n"))
          ;; Add separator comment with date
          (insert (format "\n* Collected from %s on %s\n"
                        (file-name-nondirectory current-file)
                        (format-time-string "%Y-%m-%d %H:%M:%S")))
          ;; Insert all collected TODOs
          (dolist (todo (reverse undated-todos))
            (insert todo))
          ;; Write to file
          (write-region (point-min) (point-max) todo-file)))
      ;; Return count of collected TODOs
      (length undated-todos))))))

(defun org-calendar-open-todo ()
  "Open the todo.org file for undated TODOs."
  (interactive)
  (let ((todo-file (or org-calendar-todo-file
                  (expand-file-name "~/todo.org"))))
(find-file todo-file)))

;;;; Keymap

(defvar org-calendar-mode-map
  (let ((map (make-sparse-keymap)))
(define-key map (kbd "C-c t d") #'org-calendar-open-todo)
map)
  "Keymap for org-calendar commands.")

;; Make the keymap available globally when org-calendar is loaded
(defun org-calendar--on-save ()
  "Refresh calendar when org files are saved.
Uses debouncing to avoid too many refreshes."
  (message "org-calendar--on-save: Hook triggered")
  (message "org-calendar--on-save: derived-mode-p org-mode = %s" (derived-mode-p 'org-mode))
  (message "org-calendar--on-save: ws-socket exists = %s" (if org-calendar-ws-socket t nil))
  (message "org-calendar--on-save: ws-socket open = %s"
           (if org-calendar-ws-socket (websocket-openp org-calendar-ws-socket) nil))

  (when (and (derived-mode-p 'org-mode)
         org-calendar-ws-socket
         (websocket-openp org-calendar-ws-socket))
    (let ((file (buffer-file-name)))
      (message "org-calendar--on-save: Passed initial checks, file = %s" file)
      (message "org-calendar--on-save: Checking if file is in agenda or dailies...")
      (message "org-calendar--on-save: In agenda files? %s"
               (member file (or org-calendar-agenda-files (org-agenda-files))))
      (message "org-calendar--on-save: In dailies? %s"
               (and org-calendar-dailies-directory
                    (string-prefix-p
                     (expand-file-name org-calendar-dailies-directory)
                     (expand-file-name file))))

      ;; Check if this file is in agenda files or dailies
      (when (or (member file (or org-calendar-agenda-files
                                (org-agenda-files)))
                (and org-calendar-dailies-directory
                     (string-prefix-p
                      (expand-file-name org-calendar-dailies-directory)
                      (expand-file-name file))))
        (message "org-calendar: File saved, scheduling refresh: %s" (file-name-nondirectory file))
        ;; Collect undated TODOs from daily files
        ;; (org-calendar--collect-undated-todos)  ;; Commented out on 20251216 by sdyang.
        ;; Cancel any pending refresh
        (when org-calendar--refresh-timer
          (cancel-timer org-calendar--refresh-timer))
        ;; Schedule new refresh with debounce (0.1 seconds)
        (setq org-calendar--refresh-timer
              (run-with-timer 0.1 nil
                             (lambda ()
                               (message "org-calendar: Executing scheduled refresh")
                               (setq org-calendar--refresh-timer nil)
                               (org-calendar--send-calendar-data))))))))

;;;; WebSocket Handlers


(defun org-calendar--ws-on-open (ws)
  "Handle WebSocket connection opening."
  (message "org-calendar: WebSocket connection opened")
  ;; Just store the new socket, don't close the old one
  ;; (the browser/network will handle cleanup)
  (setq org-calendar-ws-socket ws)
  (setq org-calendar--last-message-time (current-time))
  (message "org-calendar: Sending initial data...")
  (org-calendar--send-initial-data)
  (message "org-calendar: Browser connected and ready"))

(defun org-calendar--ws-on-message (_ws frame)
  "Handle incoming WebSocket messages."
  (condition-case err
      (let* ((raw-text (websocket-frame-text frame))
             (msg (json-parse-string
                   raw-text
                   :object-type 'alist
                   :array-type 'list
                   :null-object nil
                   :false-object :json-false))
             (command (alist-get 'command msg))
             (data (alist-get 'data msg)))
        (message "org-calendar: Received WebSocket command: %s" command)
        (cond
         ;; Open/create daily note for clicked date
         ((string= command "open-daily")
          (org-calendar--open-daily data))

         ;; Open file where event is defined
         ((string= command "open-file")
          (org-calendar--open-file data))

         ;; Refresh calendar data
         ((string= command "refresh")
          (message "org-calendar: Refresh command received, sending data...")
          (org-calendar--send-calendar-data))

         (t
          (message "org-calendar: Unknown command: %s" command))))
    (error
     (let ((raw-text (websocket-frame-text frame)))
       (message "org-calendar: ERROR parsing WebSocket message")
       (message "org-calendar: Raw message: %s" raw-text)
       (message "org-calendar: Parse error: %s" err)))))

(defun org-calendar--ws-on-close (ws)
  "Handle WebSocket connection closing."
  (message "org-calendar: WebSocket connection closed (socket: %s)" ws)
  (message "org-calendar: Current socket was: %s" org-calendar-ws-socket)
  (setq org-calendar-ws-socket nil)
  (message "org-calendar: Browser disconnected, socket cleared"))

;;;;;;;; Aux Functions

;;;###autoload
(defun org-calendar-organize-buffer ()
  "Organize current buffer by priority markers.
Sorts items in order: !!!, !!, !, ordinary items, [DONE].
This function must be called manually when desired."
  (interactive)
  (unless (derived-mode-p 'org-mode)
(user-error "This command only works in org-mode buffers"))
  (save-excursion
(goto-char (point-min))
(let ((entries nil)
      (buffer-content (buffer-string)))

  ;; Collect all top-level headlines
  (while (re-search-forward "^\\* " nil t)
    (let* ((start (line-beginning-position))
           (end (save-excursion
                  (if (re-search-forward "^\\* " nil t)
                      (line-beginning-position)
                    (point-max))))
           (entry (buffer-substring start end))
           (heading (buffer-substring start (line-end-position)))
           (priority nil))

      ;; Determine priority based on markers
      (cond
       ((string-match "\\[DONE\\]" heading) (setq priority 5))
       ((string-match "!!!" heading) (setq priority 1))
       ((string-match "!!" heading) (setq priority 2))
       ((string-match "!" heading) (setq priority 3))
       (t (setq priority 4)))  ; Ordinary items

      (push (list priority entry) entries)))

  ;; Sort entries by priority
  (setq entries (sort entries (lambda (a b) (< (car a) (car b)))))

  ;; Get preamble (everything before first headline)
  (goto-char (point-min))
  (let ((preamble (if (re-search-forward "^\\* " nil t)
                      (buffer-substring (point-min) (line-beginning-position))
                    "")))

    ;; Replace buffer content with sorted entries
    (erase-buffer)
    (insert preamble)
    (dolist (entry entries)
      (insert (cadr entry)))

    (message "Buffer organized by priority: !!! > !! > ! > ordinary > [DONE]")))))

;;;###autoload
(defun org-calendar-export-cache ()
  "Export cache contents to an org file for inspection.
Creates a file showing all cached events in a human-readable format."
  (interactive)
  (let* ((cache-data (org-calendar--load-cache-from-disk))
     (output-file (read-file-name "Export cache to: "
                                 default-directory
                                 nil nil
                                 "org-calendar-cache-export.org"))
     (cached-files (plist-get cache-data :files))
     (cache-version (plist-get cache-data :version)))
(if (not cache-data)
    (message "No cache data found")
  (with-temp-file output-file
    (insert "#+title: Org-Calendar Cache Export\n")
    (insert (format "#+date: %s\n" (format-time-string "%Y-%m-%d %H:%M:%S")))
    (insert (format "#+cache_version: %s\n\n" cache-version))
    (insert (format "* Cache Summary\n\n"))
    (insert (format "Total files cached: %d\n\n" (length cached-files)))

    ;; List all cached files
    (insert "* Cached Files\n\n")
    (dolist (file-entry cached-files)
      (let* ((file-path (car file-entry))
             (file-data (cdr file-entry))
             (mtime (plist-get file-data :mtime))
             (events (plist-get file-data :events))
             (event-count (length events)))
        (insert (format "** %s\n" (file-name-nondirectory file-path)))
        (insert (format "   :PROPERTIES:\n"))
        (insert (format "   :FILE_PATH: %s\n" file-path))
        (insert (format "   :MTIME: %s\n" mtime))
        (insert (format "   :EVENT_COUNT: %d\n" event-count))
        (insert (format "   :END:\n\n"))

        ;; List events from this file
        (when (> event-count 0)
          (insert "*** Events\n\n")
          (dolist (event events)
            (let-alist event
              (insert (format "**** %s\n" (or .title "Untitled")))
              (when .start
                (insert (format "     Start: %s\n" .start)))
              (when .end
                (insert (format "     End: %s\n" .end)))
              (when .allDay
                (insert "     All Day: Yes\n"))
              (when .emphasis
                (insert (format "     Emphasis: %s\n" .emphasis)))
              (when .sourceFile
                (insert (format "     Source: %s\n" .sourceFile)))
              (insert "\n"))))))))
  (find-file output-file)
  (message "Cache exported to %s" output-file)))

;;;; Minor Mode

;;;###autoload
(define-minor-mode org-calendar-mode
  "Enable org-calendar web interface."
  :lighter " OrgCalUI"
  :global t
  :group 'org-calendar
  (cond
   (org-calendar-mode
    ;; Load dependencies
    (require 'simple-httpd)
    (require 'websocket)

    ;; Start HTTP server
    (setq httpd-port org-calendar-port)
    (setq httpd-root org-calendar-app-build-dir)
    (httpd-start)

    ;; Start WebSocket server
    (setq org-calendar-ws-server
          (websocket-server
           org-calendar-websocket-port
           :host 'local
           :on-open #'org-calendar--ws-on-open
           :on-message #'org-calendar--ws-on-message
           :on-close #'org-calendar--ws-on-close))

    ;; Register auto-refresh hook
    (when org-calendar-auto-refresh
      (add-hook 'after-save-hook #'org-calendar--on-save)
      (message "org-calendar: Auto-refresh hook registered"))

    ;; Open browser if configured
    (when org-calendar-open-on-start
      (browse-url (format "http://localhost:%d" org-calendar-port)))

    (message "org-calendar started on port %d" org-calendar-port))

   (t
    ;; Cleanup
    (when org-calendar--ping-timer
      (cancel-timer org-calendar--ping-timer)
      (setq org-calendar--ping-timer nil))
    (when org-calendar-ws-server
      (websocket-server-close org-calendar-ws-server)
      (setq org-calendar-ws-server nil))
    (when org-calendar-ws-socket
      (setq org-calendar-ws-socket nil))
    (httpd-stop)
    (remove-hook 'after-save-hook #'org-calendar--on-save)
    (message "org-calendar stopped"))))


;; Interactive Commands

;;;###autoload
(defun org-calendar-open ()
  "Open org-calendar in browser."
  (interactive)
  (unless org-calendar-mode
(org-calendar-mode 1))
  ;; Only open browser if org-calendar-open-on-start is nil
  ;; (otherwise the mode activation already opened it)
  (unless org-calendar-open-on-start
    (browse-url (format "http://localhost:%d" org-calendar-port))))


;;;###autoload
(defun org-calendar-close ()
  "Close org-calendar and stop the server."
  (interactive)
  (when org-calendar-mode
(org-calendar-mode -1)))

;;;###autoload
(defun org-calendar-refresh ()
  "Manually refresh calendar data."
  (interactive)
  (if (and org-calendar-ws-socket
       (websocket-openp org-calendar-ws-socket))
  (progn
    (message "org-calendar: WebSocket state: open")
    (message "org-calendar: Sending refresh...")
    (org-calendar--send-calendar-data)
    (message "Calendar refreshed"))
(message "org-calendar is not connected - socket: %s, open: %s"
         org-calendar-ws-socket
         (when org-calendar-ws-socket (websocket-openp org-calendar-ws-socket)))))

;;;###autoload
(defun org-calendar-test-connection ()
  "Test WebSocket connection by sending a test message."
  (interactive)
  (if (not org-calendar-ws-socket)
      (message "org-calendar: No WebSocket connection")
    (message "org-calendar: WebSocket exists, testing...")
    (message "org-calendar: Socket open: %s" (websocket-openp org-calendar-ws-socket))
    (let ((result (org-calendar--send-ws-message
                   `((type . "test")
                     (data . ((message . "Hello from Emacs")))))))
      (message "org-calendar: Test send result: %s" result))))

;;;###autoload
(defun org-calendar-debug-status ()
  "Show diagnostic information about org-calendar state."
  (interactive)
  (message "=== Org-Calendar Debug Info ===")
  (message "Mode active: %s" org-calendar-mode)
  (message "Auto-refresh: %s" org-calendar-auto-refresh)
  (message "Save hook registered: %s" (member 'org-calendar--on-save after-save-hook))
  (message "WebSocket: %s" (if org-calendar-ws-socket "exists" "nil"))
  (message "WebSocket open: %s" (when org-calendar-ws-socket (websocket-openp org-calendar-ws-socket)))
  (message "Current buffer: %s" (buffer-name))
  (message "Derived from org-mode: %s" (derived-mode-p 'org-mode))
  (message "Buffer file: %s" (buffer-file-name))
  (message "Dailies directory: %s" org-calendar-dailies-directory)
  (when (buffer-file-name)
    (message "File in dailies: %s"
             (and org-calendar-dailies-directory
                  (string-prefix-p
                   (expand-file-name org-calendar-dailies-directory)
                   (expand-file-name (buffer-file-name))))))
  (message "=== End Debug Info ==="))

;;;###autoload
(defun org-calendar-reconnect ()
  "Force WebSocket reconnection by restarting the WebSocket server.
Use this if the browser seems disconnected but auto-refresh isn't working."
  (interactive)
  (if (not org-calendar-mode)
      (message "org-calendar is not running")
    (message "org-calendar: Forcing WebSocket reconnection...")
    ;; Close existing socket if any
    (when org-calendar-ws-socket
      (message "org-calendar: Closing existing socket...")
      (condition-case err
          (websocket-close org-calendar-ws-socket)
        (error (message "org-calendar: Error closing socket: %s" err)))
      (setq org-calendar-ws-socket nil))
    ;; Restart WebSocket server
    (when org-calendar-ws-server
      (message "org-calendar: Restarting WebSocket server...")
      (websocket-server-close org-calendar-ws-server)
      (setq org-calendar-ws-server nil))
    (setq org-calendar-ws-server
          (websocket-server
           org-calendar-websocket-port
           :host 'local
           :on-open #'org-calendar--ws-on-open
           :on-message #'org-calendar--ws-on-message
           :on-close #'org-calendar--ws-on-close))
    (message "org-calendar: WebSocket server restarted")
    (message "org-calendar: Please wait for browser to reconnect...")))

(provide 'org-calendar)

;; Local Variables:
;; no-byte-compile: t
;; End:
;;; org-calendar.el ends here
