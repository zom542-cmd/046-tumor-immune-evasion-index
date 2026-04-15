#!/bin/bash
set -euo pipefail

REPO_NAME="$(basename "$PWD")"
VERSION="v0.1.0"
TITLE="$VERSION"
NOTES="Input files release"

echo "Repository: $REPO_NAME"
echo "Release tag: $VERSION"

if ! command -v gh >/dev/null 2>&1; then
  echo "Error: gh CLI is not installed."
  echo "Install it first."
  exit 1
fi

if ! gh auth status >/dev/null 2>&1; then
  echo "Error: GitHub CLI is not authenticated."
  echo "Run: gh auth login"
  exit 1
fi

if [ ! -d "input" ]; then
  echo "Error: input directory not found in current directory."
  exit 1
fi

FILES=()
for f in input/*; do
  if [ -f "$f" ]; then
    FILES+=("$f")
  fi
done

if [ "${#FILES[@]}" -eq 0 ]; then
  echo "Error: no files found in input/ directory."
  exit 1
fi

USERNAME="$(gh api user --jq .login)"
REPO_FULL="$USERNAME/$REPO_NAME"
REMOTE_URL="https://github.com/$REPO_FULL.git"

echo "GitHub user: $USERNAME"

if ! gh repo view "$REPO_FULL" >/dev/null 2>&1; then
  echo "Creating repository: $REPO_FULL"
  gh repo create "$REPO_NAME" --public
else
  echo "Repository already exists: $REPO_FULL"
fi

if [ ! -d ".git" ]; then
  echo "Initializing git repository..."
  git init
  git branch -M main
else
  CURRENT_BRANCH="$(git branch --show-current || true)"
  if [ -z "$CURRENT_BRANCH" ]; then
    git checkout -B main
  elif [ "$CURRENT_BRANCH" != "main" ]; then
    git branch -M main
  fi
fi

if ! git remote get-url origin >/dev/null 2>&1; then
  git remote add origin "$REMOTE_URL"
else
  git remote set-url origin "$REMOTE_URL"
fi

touch .gitignore
if ! grep -qxF "input/" .gitignore; then
  echo "input/" >> .gitignore
fi

git rm -r --cached input >/dev/null 2>&1 || true

git add .gitignore

if [ -f "release_upload.sh" ]; then
  git add release_upload.sh
fi

if [ -f "README.md" ]; then
  git add README.md
fi

if ! git diff --cached --quiet; then
  git commit -m "Prepare repository for release assets"
fi

git push -u origin main

echo "Files to upload:"
printf ' - %s\n' "${FILES[@]}"

if gh release view "$VERSION" --repo "$REPO_FULL" >/dev/null 2>&1; then
  echo "Release already exists. Uploading with overwrite..."
  gh release upload "$VERSION" "${FILES[@]}" \
    --repo "$REPO_FULL" \
    --clobber
else
  echo "Creating release and uploading files..."
  gh release create "$VERSION" "${FILES[@]}" \
    --repo "$REPO_FULL" \
    --title "$TITLE" \
    --notes "$NOTES"
fi

echo
echo "Done."
echo "Release page:"
echo "https://github.com/$REPO_FULL/releases/tag/$VERSION"
echo
echo "Download URLs:"
for f in "${FILES[@]}"; do
  base="$(basename "$f")"
  echo "https://github.com/$REPO_FULL/releases/download/$VERSION/$base"
done
