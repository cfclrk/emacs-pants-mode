;;; pants-mode-test.el --- Tests for pants-mode  -*- lexical-binding: t; -*-

;;; Commentary:

;; Tests for package pants-mode.  Font-lock tests are skipped when the
;; tree-sitter Python grammar is not available.

;;; Code:

(require 'ert)
(require 'pants-mode)

;;; Helper functions

(defconst pants-mode-test--build-file "\
# A comment
__defaults__(all=dict(resolve=\"python-default\"))

python_sources(
    name=\"lib\",
    dependencies=[\"//3rdparty:requests\"],
    skip_mypy=True,
    timeout=60,
    **parametrize(\"py310\", resolve=\"py310\"),
)

if env(\"CI\"):
    pex_binary(name=\"bin\", entry_point=\"main.py\")
"
  "A sample BUILD file used by the font-lock tests.")

(defun pants-mode-test--face-at (needle)
  "Return the face at the first occurrence of NEEDLE in the sample file."
  (with-temp-buffer
    (insert pants-mode-test--build-file)
    (let ((treesit-font-lock-level 4))
      (pants-mode))
    (font-lock-ensure)
    (goto-char (point-min))
    (search-forward needle)
    (get-text-property (match-beginning 0) 'face)))

(defmacro pants-mode-test--with-grammar (&rest body)
  "Run BODY, or skip the test if the tree-sitter Python grammar is missing."
  (declare (indent 0))
  `(progn
     (skip-unless (treesit-language-available-p 'python))
     ,@body))

;;; Tests

(ert-deftest pants-mode-auto-mode ()
  "BUILD and BUILD.* files open in `pants-mode'."
  (dolist (file '("/repo/src/BUILD" "/repo/src/BUILD.pants"))
    (should (eq 'pants-mode (assoc-default file auto-mode-alist #'string-match-p))))
  (should-not (eq 'pants-mode
                  (assoc-default "/repo/src/BUILDING.md" auto-mode-alist
                                 #'string-match-p))))

(ert-deftest pants-mode-font-lock ()
  "Tree-sitter font-lock highlights the parts of a BUILD file."
  (pants-mode-test--with-grammar
    (should (eq 'font-lock-comment-face (pants-mode-test--face-at "# A comment")))
    (should (eq 'font-lock-builtin-face (pants-mode-test--face-at "__defaults__")))
    (should (eq 'font-lock-builtin-face (pants-mode-test--face-at "parametrize")))
    (should (eq 'pants-target-type-face (pants-mode-test--face-at "python_sources")))
    (should (eq 'pants-target-name-face (pants-mode-test--face-at "\"lib\"")))
    (should (eq 'font-lock-property-name-face (pants-mode-test--face-at "dependencies")))
    (should (eq 'font-lock-string-face (pants-mode-test--face-at "\"//3rdparty")))
    (should (eq 'font-lock-constant-face (pants-mode-test--face-at "True")))
    (should (eq 'font-lock-number-face (pants-mode-test--face-at "60")))
    ;; A target declared inside a block.
    (should (eq 'pants-target-type-face (pants-mode-test--face-at "pex_binary")))
    ;; A nested call is not a target type.
    (should-not (eq 'pants-target-type-face (pants-mode-test--face-at "dict")))))

(ert-deftest pants-mode-not-python-mode ()
  "`pants-mode' does not derive from `python-mode', so its hooks don't run."
  (with-temp-buffer
    (let ((treesit-font-lock-level 4)
          (warning-minimum-log-level :error))
      (pants-mode))
    (should-not (derived-mode-p 'python-base-mode))))

(ert-deftest pants-mode-indentation ()
  "Arguments inside a target are indented by 4 spaces."
  (with-temp-buffer
    (insert "python_sources(\nname=\"lib\",\n)\n")
    (pants-mode)
    (indent-region (point-min) (point-max))
    (should (equal "python_sources(\n    name=\"lib\",\n)\n"
                   (buffer-string)))))

;;; pants-mode-test.el ends here
