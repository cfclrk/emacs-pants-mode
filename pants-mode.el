;;; pants-mode.el --- Major mode for Pants BUILD files -*- lexical-binding: t; -*-

;; Author: Chris Clark <cfclrk@gmail.com>
;; Version: 0.0.1
;; Package-Requires: ((emacs "30.1"))
;; URL: https://github.com/cfclrk/emacs-pants-mode
;; Keywords: languages tools

;; This file is NOT part of GNU Emacs.

;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <http://www.gnu.org/licenses/>.

;;; Commentary:

;; A major mode for editing BUILD files used by the Pants build system
;; (https://www.pantsbuild.org).

;; Pants BUILD files use Python syntax, so this mode parses them with the
;; tree-sitter Python grammar.  It does not derive from `python-mode' or
;; `python-ts-mode', so Python-specific hooks (LSP clients, linters, etc.)
;; do not run in BUILD files.

;;; Code:

(require 'python)
(require 'treesit)

;;; Options

(defgroup pants ()
  "Major mode for Pants BUILD files."
  :group 'languages
  :prefix "pants-"
  :link '(url-link :tag "GitHub" "https://github.com/cfclrk/emacs-pants-mode"))

(defface pants-target-type-face
  '((t :inherit font-lock-type-face))
  "Face for target types, such as `python_sources' or `pex_binary'."
  :group 'pants)

(defface pants-target-name-face
  '((t :inherit font-lock-variable-name-face))
  "Face for the value of a target's `name' field."
  :group 'pants)

;;; Font lock

(defconst pants--keywords
  '("and" "as" "assert" "async" "await" "break" "class" "continue" "def"
    "del" "elif" "else" "except" "finally" "for" "from" "global" "if"
    "import" "in" "is" "lambda" "nonlocal" "not" "or" "pass" "raise"
    "return" "try" "while" "with" "yield")
  "Python keywords, as anonymous nodes in the tree-sitter Python grammar.")

(defconst pants--builtins
  '("__defaults__" "__dependencies_rules__" "__dependents_rules__"
    "build_file_dir" "env" "parametrize")
  "Functions that Pants makes available in every BUILD file.")

(defvar pants--treesit-font-lock-settings
  (treesit-font-lock-rules
   :language 'python
   :feature 'comment
   '((comment) @font-lock-comment-face)

   :language 'python
   :feature 'string
   '((string) @font-lock-string-face)

   :language 'python
   :feature 'target-name
   :override t
   '((keyword_argument
      name: (identifier) @_name (:equal "name" @_name)
      value: (string) @pants-target-name-face))

   :language 'python
   :feature 'keyword
   `([,@pants--keywords] @font-lock-keyword-face)

   :language 'python
   :feature 'constant
   '([(true) (false) (none)] @font-lock-constant-face)

   ;; Builtins come before target types so that a top-level call to a
   ;; builtin, like `__defaults__(...)', gets the builtin face.
   :language 'python
   :feature 'builtin
   `((call function: (identifier) @font-lock-builtin-face
           (:match ,(rx-to-string `(seq bos (or ,@pants--builtins) eos))
                   @font-lock-builtin-face)))

   :language 'python
   :feature 'target
   '((call function: (identifier) @pants--fontify-target-type))

   :language 'python
   :feature 'argument
   '((keyword_argument name: (identifier) @font-lock-property-name-face))

   :language 'python
   :feature 'number
   '([(integer) (float)] @font-lock-number-face)

   :language 'python
   :feature 'escape-sequence
   :override t
   '((escape_sequence) @font-lock-escape-face)

   :language 'python
   :feature 'bracket
   '(["(" ")" "[" "]" "{" "}"] @font-lock-bracket-face)

   :language 'python
   :feature 'delimiter
   '(["," ":" "="] @font-lock-delimiter-face)

   :language 'python
   :feature 'error
   :override t
   '((ERROR) @font-lock-warning-face))
  "Tree-sitter font-lock settings for `pants-mode'.")

;;; Font lock helpers

(defconst pants--statement-parent-types '("module" "block" "expression_statement")
  "Node types whose `call' children are statements.
Newer Python grammars hide `expression_statement', so a top-level call is
a direct child of `module' (or `block').  Older grammars wrap it in an
`expression_statement'.")

(defun pants--fontify-target-type (node override start end &rest _)
  "Fontify NODE as a target type if its call is a statement on its own.
A statement like `python_sources(...)' declares a target, whereas a nested
call like the `dict(...)' in `x=dict(...)' does not.  For OVERRIDE, START,
and END, see `treesit-font-lock-rules'."
  (let ((call (treesit-node-parent node)))
    (when (member (treesit-node-type (treesit-node-parent call))
                  pants--statement-parent-types)
      (treesit-fontify-with-override
       (treesit-node-start node) (treesit-node-end node)
       'pants-target-type-face override start end))))

;;; Major mode

;;;###autoload
(define-derived-mode pants-mode prog-mode "Pants"
  "Major mode for editing Pants BUILD files.
Requires the tree-sitter Python grammar.  See
`treesit-install-language-grammar'.
\\{pants-mode-map}"
  :syntax-table python-mode-syntax-table

  ;; Comments
  (setq-local comment-start "# ")
  (setq-local comment-start-skip (rx (+ "#") (* (syntax whitespace))))
  (setq-local comment-end "")
  (setq-local comment-use-syntax t)
  (setq-local parse-sexp-ignore-comments t)

  ;; Indentation, borrowed from python.el
  (setq-local tab-width 4)
  (setq-local indent-tabs-mode nil)
  (setq-local python-indent-offset 4)
  (setq-local python-indent-guess-indent-offset nil)
  (setq-local indent-line-function #'python-indent-line-function)
  (setq-local indent-region-function #'python-indent-region)
  (setq-local electric-indent-inhibit t)

  ;; Strings, navigation, and filling, borrowed from python.el
  (setq-local syntax-propertize-function python-syntax-propertize-function)
  (setq-local forward-sexp-function #'python-nav-forward-sexp)
  (setq-local fill-paragraph-function #'python-fill-paragraph)
  (setq-local normal-auto-fill-function #'python-do-auto-fill)

  ;; Tree-sitter
  (when (treesit-ready-p 'python)
    (treesit-parser-create 'python)
    (setq-local treesit-font-lock-settings pants--treesit-font-lock-settings)
    (setq-local treesit-font-lock-feature-list
                '((comment string)
                  (keyword constant builtin target target-name)
                  (argument number escape-sequence)
                  (bracket delimiter error)))
    (treesit-major-mode-setup)))

;; Pants reads files named BUILD and BUILD.* by default. See the
;; `[GLOBAL].build_patterns' option.
;;;###autoload
(add-to-list 'auto-mode-alist '("/BUILD\\(?:\\.[^/]*\\)?\\'" . pants-mode))

(provide 'pants-mode)
;;; pants-mode.el ends here
