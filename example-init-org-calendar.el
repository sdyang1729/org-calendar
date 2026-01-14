;;; example-init-org-calendar.el --- Example configuration for org-calendar -*- lexical-binding: t; -*-

;;; Commentary:
;; This file provides example configurations for org-calendar.
;; Copy and adapt the relevant sections to your init file.

;;; Code:

;; ============================================================================
;; Example 1: Basic Setup with straight.el
;; ============================================================================

;; Required dependencies
(use-package simple-httpd
  :straight t)

(use-package websocket
  :straight t)

(use-package org-calendar
  :straight (org-calendar
             :type git
             :local-repo "org-calendar")
  :bind
  (("C-c d" . org-calendar-open))  ; Open calendar with C-c d

  :custom
  ;; REQUIRED: Set your dailies directory
  (org-calendar-dailies-directory "~/org/dailies")

  ;; Optional: Auto-open browser when starting org-calendar-mode
  ;; Note: Only works if you don't use :defer t, or if you add :init (org-calendar-mode 1)
  (org-calendar-open-on-start nil)

  ;; Optional: Auto-refresh calendar when org files are saved
  (org-calendar-auto-refresh t)

  ;; Optional: Maximum events to show per day before "more" link
  (org-calendar-day-max-events 3)

  ;; Optional: Server port configuration
  (org-calendar-port 35912)
  (org-calendar-websocket-port 35913)

  ;; Optional: If org-expand-periodic-events is in a custom location
  ;; (org-calendar-expand-periodic-events-directory "~/path/to/org-expand-periodic-events")
  )

;; ============================================================================
;; Example 2: Advanced Setup with Korean Locale and Custom Templates
;; ============================================================================

(use-package org-calendar
  :straight (org-calendar :type git :local-repo "org-calendar")
  :bind ("C-c d" . org-calendar-open)

  :custom
  ;; Dailies directory (REQUIRED)
  (org-calendar-dailies-directory "~/org-roam/daily")

  ;; Locale settings
  (org-calendar-locale 'ko)  ; Options: 'en (English), 'ko (Korean), 'custom

  ;; National holidays
  (org-calendar-national-holidays 'kr)  ; Options: 'auto, 'none, 'kr, or custom list

  ;; Custom holidays file
  ;; If nil, defaults to holidays.org in org-calendar-dailies-directory
  (org-calendar-holidays-file "~/org/holidays.org")

  ;; Daily template selection
  ;; Options: nil (uses org-calendar-daily-template), "Korean", "Minimal", "Default"
  (org-calendar-default-template-name "Korean")

  ;; Events per day before "more" link
  (org-calendar-day-max-events 6)

  ;; Auto-refresh on save
  (org-calendar-auto-refresh t))

;; ============================================================================
;; Example 3: Custom Emphasis Markers and Colors
;; ============================================================================

(use-package org-calendar
  :straight (org-calendar :type git :local-repo "org-calendar")
  :bind ("C-c d" . org-calendar-open)

  :custom
  (org-calendar-dailies-directory "~/org/dailies")

  ;; Customize emphasis marker colors
  ;; Format: ((marker . (:foreground "color" :background "color")) ...)
  (org-calendar-emphasis-markers
   '(("!!!" . (:foreground "red"    :background "yellow"))
     ("!!"  . (:foreground "red"    :background nil))
     ("!"   . (:foreground "orange" :background nil))))

  ;; Visual customization
  (org-calendar-background-color "#f5f5f5")
  (org-calendar-event-default-color "#3788d8")
  (org-calendar-font-family "Helvetica, Arial, sans-serif")
  (org-calendar-font-size "14px"))

;; ============================================================================
;; Example 4: Custom Daily Templates
;; ============================================================================

(use-package org-calendar
  :straight (org-calendar :type git :local-repo "org-calendar")
  :bind ("C-c d" . org-calendar-open)

  :custom
  (org-calendar-dailies-directory "~/org/dailies")

  ;; Define custom templates
  (org-calendar-daily-templates
   '(("Default" .
      "#+title: %Y-%m-%d %A\n\n* Schedule\n* Tasks\n* Notes\n")

     ("Detailed" .
      "#+title: %Y-%m-%d %A\n\n* Morning\n* Afternoon\n* Evening\n* Reflections\n")

     ("Simple" .
      "#+title: %Y-%m-%d\n\n* Notes\n")))

  ;; Use specific template by default
  (org-calendar-default-template-name "Detailed"))

;; ============================================================================
;; Example 5: Complete Setup with All Features
;; ============================================================================

(use-package org-calendar
  :straight (org-calendar :type git :local-repo "org-calendar")

  ;; Remove :defer t if you want to auto-start with org-calendar-open-on-start
  ;; :defer t

  :bind
  (("C-c d" . org-calendar-open)
   ("C-c t d" . org-calendar-open-todo))  ; Open TODO file

  :custom
  ;; === REQUIRED ===
  (org-calendar-dailies-directory "~/org-roam/daily")

  ;; === Basic Settings ===
  (org-calendar-open-on-start nil)
  (org-calendar-auto-refresh t)
  (org-calendar-day-max-events 6)

  ;; === Localization ===
  (org-calendar-locale 'en)
  (org-calendar-national-holidays 'auto)
  (org-calendar-holidays-file "~/org/holidays.org")

  ;; === Templates ===
  (org-calendar-default-template-name "Default")

  ;; === Network Ports ===
  (org-calendar-port 35912)
  (org-calendar-websocket-port 35913)

  ;; === Visual Customization ===
  (org-calendar-background-color "#ffffff")
  (org-calendar-event-default-color "#3788d8")
  (org-calendar-font-family "system-ui, sans-serif")
  (org-calendar-font-size "14px")

  ;; === Emphasis Markers ===
  (org-calendar-emphasis-markers
   '(("!!!" . (:foreground "red"  :background "yellow"))
     ("!!"  . (:foreground "red"  :background nil))
     ("!"   . (:foreground "blue" :background nil))))

  ;; === TODO Collection ===
  (org-calendar-todo-file "~/org/todo.org")

  ;; === org-expand-periodic-events (if custom location) ===
  ;; (org-calendar-expand-periodic-events-directory "~/.emacs.d/private/org-expand-periodic-events")

  ;; === Org Files to Monitor ===
  (org-calendar-org-files
   '("~/org/work.org"
     "~/org/personal.org"
     "~/org/projects.org")))

;; ============================================================================
;; Example 6: Custom National Holidays
;; ============================================================================

(use-package org-calendar
  :straight (org-calendar :type git :local-repo "org-calendar")
  :bind ("C-c d" . org-calendar-open)

  :custom
  (org-calendar-dailies-directory "~/org/dailies")

  ;; Define custom national holidays
  ;; Format: ((\"YYYY-MM-DD\" . \"Holiday Name\") ...)
  (org-calendar-national-holidays
   '(("2026-01-01" . "New Year's Day")
     ("2026-07-04" . "Independence Day")
     ("2026-12-25" . "Christmas Day")
     ("2026-11-26" . "Thanksgiving"))))

;; ============================================================================
;; Example 7: Installation via package.el (ELPA/MELPA)
;; ============================================================================

;; Note: Adjust if org-calendar becomes available on MELPA
(use-package org-calendar
  :ensure t  ; Use :ensure instead of :straight for package.el

  :bind ("C-c d" . org-calendar-open)

  :custom
  (org-calendar-dailies-directory "~/org/dailies")
  (org-calendar-day-max-events 3))

;; ============================================================================
;; Troubleshooting Notes
;; ============================================================================

;; 1. If org-calendar-open-on-start doesn't work:
;;    - Remove :defer t from use-package
;;    - Or add :init (org-calendar-mode 1) to auto-start the mode

;; 2. If date range expansion (<date>--<date>) doesn't work:
;;    - Install org-expand-periodic-events
;;    - Set org-calendar-expand-periodic-events-directory if in custom location

;; 3. If calendar doesn't auto-refresh:
;;    - Check that org-calendar-auto-refresh is t
;;    - Make sure you're editing files in org-calendar-org-files or dailies directory

;; 4. If emphasis markers (!, !!, !!!) don't show:
;;    - Make sure they're at the start of the headline
;;    - Format: "* !!! Important Event" or "* !! Medium Priority"

;; 5. If holidays don't appear:
;;    - Check holidays.org exists in dailies directory
;;    - Or set org-calendar-holidays-file to the correct path
;;    - Verify date format is YYYY-MM-DD

;;; example-init-org-calendar.el ends here
