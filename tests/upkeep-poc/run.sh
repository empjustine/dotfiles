#!/bin/sh
# run.sh — proof-of-concept checks for the declarative upkeep schema.
# Gate: run by hand (tests/upkeep-poc/run.sh); the fakes make it host-neutral.
# shellcheck disable=SC2016,SC2310
# SC2016: the JSON intentionally carries a literal ${CREDENTIALS_DIRECTORY}.
# SC2310: several expected-failure calls are intentionally used in if conditions.
set -eu

here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
root=$(CDPATH='' cd -- "$here/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT INT TERM

export DOTFILES="$root"
export PATH="$here/fakes:$PATH"
export POC_LOG="$tmp/log"
export POC_SSH_LOG="$tmp/ssh"
: >"$POC_LOG"
: >"$POC_SSH_LOG"
failures=0

fail() {
	printf 'FAIL: %s\n' "$*" >&2
	failures=$((failures + 1))
}

pass() {
	printf 'ok: %s\n' "$*"
}

reset() {
	: >"$POC_LOG"
	: >"$POC_SSH_LOG"
}

allocator() {
	python3 "$root/bin/upkeep-everything-2.py" "$@"
}

expect_log() {
	expected=$1
	actual=$(cat "$POC_LOG")
	if [ "$actual" != "$expected" ]; then
		fail "$2: log was '$actual', expected '$expected'"
		return 0
	fi
	pass "$2"
}

expect_grep() {
	if grep -Fq -- "$1" "$2"; then
		pass "$3"
	else
		fail "$3: missing '$1'"
	fi
}

expect_no_grep() {
	if grep -Fq -- "$1" "$2"; then
		fail "$3: unexpected '$1'"
	else
		pass "$3"
	fi
}

# --- plan output: numbered steps, asserts and phases ----------------------
reset
if allocator plan --manifest "$here/manifest.json" >"$tmp/plan" 2>&1; then
	pass "plan reads the new schema"
else
	fail "plan rejected the new schema"
fi
expect_grep 'argv 1/2: poc-step one' "$tmp/plan" "plan lists numbered argv entries"
expect_grep 'assert: path_exists(/nonexistent-poc)' "$tmp/plan" "plan lists asserts"
expect_grep 'phase: maintenance' "$tmp/plan" "plan lists phases"

# --- phase selection ------------------------------------------------------
reset
if allocator plan --phase boot --manifest "$here/manifest.json" >"$tmp/phase" 2>&1; then
	pass "phase selection parses"
else
	fail "phase selection failed"
fi
expect_grep 'phase-boot' "$tmp/phase" "phase boot is selected"
expect_no_grep '^ok ' "$tmp/phase" "maintenance jobs stay out of phase boot"

# --- serial steps, in order ----------------------------------------------
reset
if allocator run steps --local --manifest "$here/manifest.json" >"$tmp/steps" 2>&1; then
	pass "serial steps succeed"
else
	fail "serial steps failed"
fi
expect_log 'ok
one
two' "steps run serially behind their dependency"
expect_no_grep 'IDLE' "$tmp/steps" "a run that makes progress says nothing about idling"

# --- a failed step stops the list and skips descendants ------------------
reset
if allocator run fail child --local --manifest "$here/manifest.json" >"$tmp/fail" 2>&1; then
	fail "a failed step should fail the run"
else
	pass "a failed step fails the run"
fi
expect_log 'one
stop-here' "the step after a failure is not started"
expect_grep 'skipped' "$tmp/fail" "the descendant is skipped"

# --- allow_failure continues ---------------------------------------------
reset
if allocator run allow --local --manifest "$here/manifest.json" >"$tmp/allow" 2>&1; then
	pass "allow_failure continues"
else
	fail "allow_failure did not continue"
fi
expect_log 'allowed
after-allowed' "allow_failure runs the next step"

# --- asserts are loud and stop the job -----------------------------------
reset
if allocator run assert-bad --local --manifest "$here/manifest.json" >"$tmp/assert" 2>&1; then
	fail "a failed assert should fail the job"
else
	pass "a failed assert fails the job"
fi
expect_grep 'ASSERT assert-bad' "$tmp/assert" "the assert failure is printed"
expect_log '' "an assert failure starts no step"

# --- credentials fail closed outside the systemd backend -----------------
reset
if allocator run cred --local --manifest "$here/manifest.json" >"$tmp/cred" 2>&1; then
	fail "credentials should fail closed without systemd"
else
	pass "credentials fail closed without systemd"
fi
expect_grep 'credentials require the systemd backend' "$tmp/cred" "the credential rule is explained"
expect_log '' "no step ran without a credential directory"

# --- shutdown ordering ---------------------------------------------------
reset
if allocator run --phase shutdown --local --manifest "$here/lifecycle.json" >"$tmp/life" 2>&1; then
	pass "shutdown chain succeeds"
else
	fail "shutdown chain failed"
fi
expect_log 'sync
systemctl --user stop syncthing.service
sync
sync -f /proc
umount /proc
cryptsetup luksClose luks-demo' "writers stop, sync runs, unmount precedes lock"

# --- deferred ${CREDENTIALS_DIRECTORY} expansion --------------------------
reset
if CREDENTIALS_DIRECTORY="$tmp/cred" python3 "$root/bin/upkeep_steps.py" \
	--steps '[["poc-step","${CREDENTIALS_DIRECTORY}/key"]]' >"$tmp/deferred" 2>&1; then
	pass "deferred credential directory expands"
else
	fail "deferred credential directory failed"
fi
expect_log "$tmp/cred/key" "the step sees the unit credential directory"

# --- remote steps keep one SSH connection --------------------------------
reset
if python3 "$root/bin/upkeep_steps.py" --host demo \
	--steps '[["poc-step","remote-one"],["poc-step","remote-two"]]' >"$tmp/remote" 2>&1; then
	pass "remote steps succeed"
else
	fail "remote steps failed"
fi
expect_log 'remote-one
remote-two' "remote steps run in order"
ssh_connections=$(wc -l <"$POC_SSH_LOG")
if [ "$ssh_connections" -eq 1 ]; then
	pass "remote steps use one SSH connection"
else
	fail "remote steps opened more than one SSH connection"
fi

# --- an idle scheduler explains itself and gives up ----------------------
# A job that can never be satisfied must not spin or hang: the runner prints
# what retains it, repeats on an interval, and then fails with a verdict.
reset
printf '%s\n' '{"resources":{"disk":1},"jobs":[{"name":"too-big","resources":{"disk":2},"argv":[["poc-step","never"]]}]}' >"$tmp/idle.json"
if UPKEEP_IDLE_INTERVAL=1 UPKEEP_IDLE_LIMIT=2 python3 "$root/bin/upkeep-everything-2.py" \
	run --local --manifest "$tmp/idle.json" >"$tmp/idle" 2>&1; then
	fail "an impossible job should not exit 0"
else
	pass "an impossible job ends the run"
fi
expect_grep 'IDLE ' "$tmp/idle" "the idle scheduler warns instead of idling silently"
expect_grep 'disk 1/1 free, needs 2' "$tmp/idle" "the warning names the retaining resource"
expect_grep 'scheduler stuck' "$tmp/idle" "the idle run ends with a verdict"
expect_log '' "an impossible job starts nothing"

# --- ssh-upkeep is pool-gated, atomic and idempotent ---------------------
# The generated config is derived from files on the external pool. A missing
# pool or a half-written file used to leave a truncated config behind.
home="$tmp/home"
pool="$tmp/pool"
# The scripts carry the pool place as a constant, so the test runs a copy with
# the one path rewritten rather than a knob the scripts would have to read.
mkdir -p "$tmp/bin"
sed "s#/var/mnt/quadronegro#$pool#g" "$root/bin/-ssh-upkeep.sh" >"$tmp/bin/-ssh-upkeep.sh"
ssh_upkeep="$tmp/bin/-ssh-upkeep.sh"
mkdir -p "$home" "$pool/var/lib/syncthing/m2du8-4ohp3/markor" "$pool/var/lib/syncthing/dqsl8-5uyyl/markor"
printf '%s\n' '[{"ifname":"wlan0","addr_info":[{"family":"inet6","mngtmpaddr":true,"local":"fd00::1"},{"family":"inet","local":"192.0.2.10"}]}]' \
	>"$pool/var/lib/syncthing/m2du8-4ohp3/markor/ip.json"
printf '%s\n' '[{"ifname":"wlan0","addr_info":[{"family":"inet6","mngtmpaddr":true,"local":"fd00::2"},{"family":"inet","local":"192.0.2.11"}]}]' \
	>"$pool/var/lib/syncthing/dqsl8-5uyyl/markor/ip.json"
ssh_config="$home/.ssh/config.d/dev.termux.config"
expect_grep 'pool=/var/mnt/quadronegro' "$root/bin/-ssh-upkeep.sh" \
	"the pool place is a constant in the script"
expect_no_grep 'UPKEEP_POOL' "$root/bin/-ssh-upkeep.sh" "the script reads no mount-place override"

if POC_MOUNTPOINTS='' HOME="$home" sh "$ssh_upkeep" >"$tmp/ssh-guard" 2>&1; then
	fail "ssh-upkeep should refuse an unmounted pool"
else
	pass "ssh-upkeep refuses an unmounted pool"
fi
expect_grep 'is not a mount point' "$tmp/ssh-guard" "the guard names the missing mount"
if [ -e "$ssh_config" ]; then
	fail "ssh-upkeep wrote a config without its pool"
else
	pass "no config is written without the pool"
fi

if POC_MOUNTPOINTS="$pool" HOME="$home" sh "$ssh_upkeep" >"$tmp/ssh-one" 2>&1; then
	pass "ssh-upkeep renders the phones"
else
	ssh_out=$(cat "$tmp/ssh-one")
	fail "ssh-upkeep failed: $ssh_out"
fi
expect_grep 'HostName fd00::1' "$ssh_config" "the v6 address is preferred"
expect_grep 'Host moto-x4.termux' "$ssh_config" "the second phone is rendered"
cp "$ssh_config" "$tmp/ssh-first"

if POC_MOUNTPOINTS="$pool" HOME="$home" sh "$ssh_upkeep" >"$tmp/ssh-two" 2>&1; then
	pass "a second run succeeds"
else
	ssh_out=$(cat "$tmp/ssh-two")
	fail "a second run failed: $ssh_out"
fi
if cmp -s "$tmp/ssh-first" "$ssh_config"; then
	pass "a second run rewrites the same bytes"
else
	fail "a second run changed the config"
fi

mv "$pool/var/lib/syncthing/dqsl8-5uyyl/markor/ip.json" "$tmp/ip-moved.json"
if POC_MOUNTPOINTS="$pool" HOME="$home" sh "$ssh_upkeep" >"$tmp/ssh-bad" 2>&1; then
	fail "a missing address file should fail the render"
else
	pass "a missing address file fails the render"
fi
expect_grep 'cannot read' "$tmp/ssh-bad" "the failure names the unreadable file"
if cmp -s "$tmp/ssh-first" "$ssh_config"; then
	pass "a failed render leaves the last config intact"
else
	fail "a failed render damaged the config"
fi
staged=$(find "$home/.ssh/config.d" -name '.dev.termux.config.*' -print)
if [ -n "$staged" ]; then
	fail "the staged file was left behind"
else
	pass "no staged file is left behind"
fi

# --- systemd executor loads credentials as a unit property -------------
reset
if python3 "$root/bin/upkeep_systemd_exec.py" --timeout 5 \
	--credential demo "$tmp/source" unit-demo -- poc-step systemd >"$tmp/exec" 2>&1; then
	pass "the systemd executor builds its command"
else
	fail "the systemd executor failed"
fi
expect_grep '--property=LoadCredentialEncrypted=demo:' "$POC_LOG" "the credential property is present"
expect_grep '--unit=unit-demo' "$POC_LOG" "the transient unit name is passed"

# --- backward compatibility and POC manifests ---------------------------
if allocator plan --manifest "$root/config/upkeep/jobs.json" >"$tmp/legacy" 2>&1; then
	pass "the existing jobs.json still plans"
else
	fail "the existing jobs.json no longer plans"
fi
expect_grep 'rpm-download' "$tmp/legacy" "the legacy DAG is intact"
expect_grep 'after: podman-build, warp-off' "$tmp/legacy" "the disk writers start after the tunnel drops"
expect_grep 'after: ssh-upkeep' "$tmp/legacy" "remote jobs wait for the ssh config"
expect_grep 'argv 1/3: podman rmi --ignore ghcr.io/empjustine/filesynchronization' "$tmp/legacy" \
	"the image build is declarative argv, not a script hop"
expect_no_grep 'upkeep-local/podman-build.sh' "$tmp/legacy" "nothing still calls the build script"
expect_grep 'systemctl --user start syncthing.service' "$tmp/legacy" "syncthing starts through its unit"
expect_grep 'systemctl --user start transmission.service' "$tmp/legacy" "transmission starts through its unit"
expect_no_grep '-start-syncthing.sh' "$tmp/legacy" "nothing still calls the start script"
expect_grep 'argv 1/3: sudo systemctl disable dnf-makecache.timer' "$tmp/legacy" \
	"the oracle service pruning is declarative"
expect_grep 'sudo loginctl enable-linger opc' "$tmp/legacy" "the oracle container step is declarative"
expect_no_grep 'oracle-containers.sh' "$tmp/legacy" "nothing still calls the container script"
expect_no_grep 'oracle-services.sh' "$tmp/legacy" "nothing still calls the services script"
if allocator plan --manifest "$root/config/upkeep/declarative-poc.json" >"$tmp/poc" 2>&1; then
	pass "declarative-poc.json plans"
else
	fail "declarative-poc.json does not plan"
fi
expect_grep 'podman-build-poc' "$tmp/poc" "the build steps are present"
if allocator plan --manifest "$root/config/upkeep/quadronegro.json" >"$tmp/quadronegro" 2>&1; then
	pass "quadronegro.json plans"
else
	fail "quadronegro.json does not plan"
fi
expect_grep 'quadronegro-unlock-members' "$tmp/quadronegro" "the unlock job is present"
expect_grep 'credentials: ' "$tmp/quadronegro" "plan shows credential IDs"
expect_grep 'luks-3ddf2a7e-ca8a-42a7-be96-27cbdf1ca49b' "$tmp/quadronegro" "the member credential ID is visible"
expect_no_grep 'credstore.encrypted' "$tmp/quadronegro" "plan never prints credential sources"
expect_grep 'mount UUID=a95e1c63-2126-4d6c-b682-7dfbc2d1b631' "$tmp/quadronegro" "the mount uses the filesystem UUID"
expect_grep 'block_device_exists(a95e1c63' "$tmp/quadronegro" "the filesystem device is asserted"

# --- the shape contract rejects drift ------------------------------------
# A reference shape is only useful if malformed variants fail loudly.
reject_shape() {
	label=$1
	expected=$2
	printf '%s
' "$3" >"$tmp/shape.json"
	if allocator plan --manifest "$tmp/shape.json" >"$tmp/shape.out" 2>&1; then
		fail "$label was accepted"
	else
		pass "$label is rejected"
	fi
	expect_grep "$expected" "$tmp/shape.out" "$label reports the rule"
}

reject_shape "an unknown job field" "unknown job fields" '{"resources":{},"jobs":[{"name":"x","argv":[["poc-step","x"]],"bogus":1}]}'
reject_shape "the old steps field" "legacy 'steps' field" '{"resources":{},"jobs":[{"name":"x","steps":[["poc-step","x"]]}]}'
reject_shape "a flat argv" "argv 1 must be a non-empty list" '{"resources":{},"jobs":[{"name":"x","argv":["poc-step","x"]}]}'
reject_shape "an empty argv list" "argv must be a non-empty list of argv lists" '{"resources":{},"jobs":[{"name":"x","argv":[]}]}'
reject_shape "an empty inner argv" "argv 2 must be a non-empty list" '{"resources":{},"jobs":[{"name":"x","argv":[["poc-step","x"],[]]}]}'
reject_shape "allow_failure out of range" "allow_failure names step 2" '{"resources":{},"jobs":[{"name":"x","argv":[["poc-step","x"]],"allow_failure":[2]}]}'
reject_shape "allow_failure for a script" "allow_failure names step 1" '{"resources":{},"jobs":[{"name":"x","script":"/bin/true","allow_failure":[1]}]}'
reject_shape "a script combined with argv" "script cannot be combined" '{"resources":{},"jobs":[{"name":"x","script":"/bin/true","argv":[["true"]]}]}'
reject_shape "an invalid phase" "phase must be one of" '{"resources":{},"jobs":[{"name":"x","phase":"weekly","argv":[["poc-step","x"]]}]}'
reject_shape "credentials on a remote job" "credentials are local" '{"resources":{},"jobs":[{"name":"x","host":"demo","credentials":{"id":"/tmp/key"},"argv":[["true"]]}]}'
reject_shape "an unknown assert type" "unknown type" '{"resources":{},"jobs":[{"name":"x","argv":[["poc-step","x"]],"assert":[{"bogus":"x"}]}]}'
reject_shape "an unknown expansion" "unknown expansion" '{"resources":{},"jobs":[{"name":"x","argv":[["poc-step","${NOPE}"]]}]}'
reject_shape "an unknown default" "unknown defaults" '{"resources":{},"defaults":{"bogus":1},"jobs":[{"name":"x","argv":[["poc-step","x"]]}]}'
reject_shape "a job with no action" "no argv or script" '{"resources":{},"jobs":[{"name":"x"}]}'
reject_shape "a job with only allow_failure" "no argv or script" '{"resources":{},"jobs":[{"name":"x","allow_failure":[]}]}'

if [ "$failures" -ne 0 ]; then
	printf '%s failure(s)\n' "$failures" >&2
	exit 1
fi
printf 'all declarative upkeep POC checks passed\n'
