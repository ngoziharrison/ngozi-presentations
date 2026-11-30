#!/usr/bin/env bash

# A script that compiles all of the .tex files within my folder of latex diagrams that saves them as svg files to be displayed in the presentation. svg files are saved to the images folder

set -u

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
latex_dir="$script_dir/latex"
images_dir="$script_dir/images"

if ! command -v pdflatex >/dev/null 2>&1; then
	printf 'Required command not found: pdflatex\n' >&2
	exit 1
fi

if command -v pdftocairo >/dev/null 2>&1; then
	converter=pdftocairo
elif command -v dvisvgm >/dev/null 2>&1; then
	converter=dvisvgm
else
	printf 'Required SVG converter not found: install pdftocairo or dvisvgm\n' >&2
	exit 1
fi

if [[ ! -d "$latex_dir" ]]; then
	printf 'LaTeX directory not found: %s\n' "$latex_dir" >&2
	exit 1
fi

mkdir -p -- "$images_dir" || exit 1
build_dir=$(mktemp -d) || exit 1
trap 'rm -rf -- "$build_dir"' EXIT

shopt -s nullglob
sources=("$latex_dir"/*.tex)
if ((${#sources[@]} == 0)); then
	printf 'No .tex files found in %s\n' "$latex_dir"
	exit 0
fi

failed=0
for source in "${sources[@]}"; do
	filename=${source##*/}
	name=${filename%.tex}
	printf 'Compiling %s\n' "$filename"
	if ! (cd -- "$latex_dir" && pdflatex -interaction=nonstopmode -halt-on-error -output-directory="$build_dir" "$filename") >"$build_dir/output.log" 2>&1; then
		printf 'Failed to compile %s:\n' "$filename" >&2
		cat "$build_dir/output.log" >&2
		failed=1
		continue
	fi
	if [[ $converter == pdftocairo ]]; then
		pdftocairo -svg "$build_dir/$name.pdf" "$build_dir/$name.svg"
	else
		dvisvgm --pdf --no-fonts --output="$build_dir/$name.svg" "$build_dir/$name.pdf"
	fi
	if [[ $? -ne 0 ]]; then
		printf 'Failed to convert %s to SVG\n' "$filename" >&2
		failed=1
		continue
	fi
	if ! mv -f -- "$build_dir/$name.svg" "$images_dir/$name.svg"; then
		printf 'Failed to save SVG for %s\n' "$filename" >&2
		failed=1
		continue
	fi
	printf 'Wrote %s\n' "$images_dir/$name.svg"
done

exit "$failed"