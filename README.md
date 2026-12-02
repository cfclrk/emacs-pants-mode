# pants-mode

An Emacs major mode for editing BUILD files used by the [Pants][] build system.

[Pants]: https://www.pantsbuild.org

## How To

This package requires the python grammar installed for treesitter. Ensure you have it:

```emacs-lisp
(use-package treesit
  :ensure nil
  :config
  (setq treesit-language-source-alist
        '((python . ("https://github.com/tree-sitter/tree-sitter-python")))))
```

And then run `M-x treesit-install-language-grammar` and select `python`.

For an in-depth intro to tree-sitter and how to install language grammars, see <https://www.masteringemacs.org/article/how-to-get-started-tree-sitter>.

## Development

This project uses [Eldev][].

```shell
eldev test
eldev compile --warnings-as-errors
eldev lint
```

[Eldev]: https://github.com/emacs-eldev/eldev
