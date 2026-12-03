#!/usr/bin/env bash
# Test the installer against a locally built release signed with a throwaway
# key: a fresh install, an upgrade in place, and a tampered download that
# must be refused. Runs in CI (and in an Arch container) with GNU tar.
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
t="$(mktemp -d)"
trap 'rm -rf "$t"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }

ssh-keygen -q -t ed25519 -N '' -C test -f "$t/key"
pub="$(cut -d' ' -f1,2 "$t/key.pub")"
# The installer under test, with the throwaway key pinned in place of the real one.
sed -E "s|(local allowed_signer='[^ ]+ namespaces=\"[^\"]+\" )ssh-ed25519 [A-Za-z0-9+/=]+'|\\1$pub'|" \
  "$repo/installer/install.sh" > "$t/install.sh"
grep -q "$pub" "$t/install.sh" || fail "couldn't pin the test key in the installer"

release() { # release DIR: build and sign the current tree into DIR
  "$repo/release/build.sh" "$1" >/dev/null
  ssh-keygen -q -Y sign -f "$t/key" -n sigmaos-m-test-release "$1/sigmaos-m-test.tar.gz"
}
install_from() { HOME="$t/home" XDG_DATA_HOME= PATH="$t/home/.local/bin:$PATH" SIGMAOS_M_TEST_RELEASES="file://$1" bash "$t/install.sh"; }

# The install line is the lab's, and the release is this repository's latest Lab release.
grep -qF 'curl -fsSL https://lab.sigmaos-mac.org/install | bash' "$repo/installer/install.sh" || fail "the installer doesn't name the Lab address"
grep -qF 'https://github.com/AaryanSinghChauhan09/sigmaos-maclab/releases/latest/download' "$repo/installer/install.sh" || fail "the installer doesn't take the release from this repository"
if grep -qE 'sigmaos-m-testing\.org/install|maralcbr/sigmaos-m-testing' "$repo/installer/install.sh"; then fail "the installer still names the old site"; fi

release "$t/r1"
out="$(install_from "$t/r1")"
grep -q "Installed sigmaos-m-test" <<<"$out" || fail "fresh install: $out"
"$t/home/.local/bin/sigmaos-m-test" --version | grep -q "sigmaos-m-test $(<"$t/r1/VERSION")" || fail "installed CLI doesn't run"
[[ -f "$t/home/.local/share/sigmaos-m-test/sigmaos_m_test/catalogue.json" ]] || fail "catalogue not bundled"
"$t/home/.local/bin/sigmaos-m-test" --help | grep -q -- '--upload REPORT' || fail "the installed CLI can't upload a saved report"
[[ "$("$t/home/.local/bin/sigmaos-m-test" --upload "$t/none.json" 2>&1)" == "Can't read $t/none.json (No such file or directory). Nothing was uploaded." ]] || fail "--upload of a missing file"

# Upgrade in place: a stray file from the old version must not survive.
touch "$t/home/.local/share/sigmaos-m-test/stray"
out="$(install_from "$t/r1")"
grep -q "Reinstalled" <<<"$out" || fail "re-run: $out"
[[ ! -e "$t/home/.local/share/sigmaos-m-test/stray" ]] || fail "upgrade kept old files"
echo "9.9.9" > "$t/home/.local/share/sigmaos-m-test/VERSION"
out="$(install_from "$t/r1")"
grep -q "Upgraded sigmaos-m-test 9.9.9 -> " <<<"$out" || fail "upgrade message: $out"

# A tarball that doesn't match its signature is refused and changes nothing.
mkdir "$t/bad" && cp "$t/r1"/* "$t/bad/"
printf 'x' >> "$t/bad/sigmaos-m-test.tar.gz"
before="$(ls -la "$t/home/.local/share/sigmaos-m-test")"
if out="$(install_from "$t/bad" 2>&1)"; then fail "tampered release was installed"; fi
grep -q "signature doesn't match" <<<"$out" || fail "tampered: $out"
[[ "$before" == "$(ls -la "$t/home/.local/share/sigmaos-m-test")" ]] || fail "tampered release changed the install"

# A release signed by some other key is refused too.
ssh-keygen -q -t ed25519 -N '' -C other -f "$t/other"
mkdir "$t/other-r" && cp "$t/r1/sigmaos-m-test.tar.gz" "$t/other-r/"
ssh-keygen -q -Y sign -f "$t/other" -n sigmaos-m-test-release "$t/other-r/sigmaos-m-test.tar.gz"
if install_from "$t/other-r" >/dev/null 2>&1; then fail "release signed by another key was installed"; fi

echo "installer ok"
