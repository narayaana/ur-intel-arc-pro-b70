# Plan — Restore Intel Arc Pro B70 32 GB BAR window

**Date:** 2026-05-23
**Symptom:** `sudo lspci -v -s 0a:00.0` shows only one memory line (16 MB Region 0). The second line (BAR 2 — 32 GB VRAM window) is gone. Card and driver otherwise enumerate.

---

## Root cause

The Battlemage G31 exposes an SR-IOV capability with `sriov_totalvfs = 4`. Each VF reserves an 8 GB BAR 2 (Virtual Resizable BAR `current size: 8GB`), so the kernel reserves an **aggregate 32 GB VF BAR 2 window (BAR 9)** at PCI enumeration — *before any driver loads*.

The upstream bridge `00:04.1` prefetchable window is 88 GB. It needs to hold:

| BAR | Size | Alignment |
|---|---|---|
| PF BAR 2 (VRAM) | 32 GB | 32 GB |
| Aggregate VF BAR 2 | 32 GB | 32 GB |
| PF BAR 0 | 16 MB | 16 MB |
| Aggregate VF BAR 0 | 64 MB | 16 MB |
| ROM | 2 MB | 2 MB |

Only two 32 GB-aligned slots fit in the 88 GB window. PF BAR 0 keeps landing inside one of those slots, blocking the VF aggregate, and the kernel resolves the collision by **deassigning PF BAR 2**. Confirmed in dmesg:

```
pci 0000:0a:00.0: BAR 2 [mem size 0x800000000 64bit pref]: can't assign; no space
pci 0000:0a:00.0: BAR 2 [mem size 0x800000000 64bit pref]: failed to assign
```

---

## What does NOT work (already tried across boots -5 .. 0)

- `pci=nosriov` — **not a valid kernel parameter**. Silently ignored.
- `xe.max_vfs=0` — only stops the `xe` driver from spawning VFs. PCI core has already reserved VF BARs before the driver loads.
- `pci=realloc,hpmemsize=32G` — `hpmemsize` controls hotplug-bridge reservations, not SR-IOV BAR placement.
- The Makefile target `apply-kernel-fixes` (current uncommitted version) bakes the three lines above into GRUB. **None of them fix it.**

---

## Hardware / firmware context

- Laptop: TUXEDO InfinityBook Pro AMD Gen10
- BIOS: AMI core, version `N.1.08A04` dated 2025-10-16, **skinned by Tuxedo** (does not look like AMI to the user)
- Tuxedo BIOS hides advanced menus by default — no SR-IOV / Above 4G / Re-Size BAR toggles visible to the user
- EFI variables: only AMD PBS / AOD setup vars exposed; no PCI/SR-IOV var → `setup_var.efi` cannot help
- `fwupdmgr` does **not** list the BIOS as LVFS-updatable for this model → no firmware-update route

---

## Three paths forward

### Path 1 (CLEAN — recommended) — Get the BIOS unlock combo from Tuxedo support

Email or forum-post Tuxedo support with:

> Model: TUXEDO InfinityBook Pro AMD Gen10
> BIOS: `N.1.08A04` dated 2025-10-16
> Request: advanced-menu unlock key combination, and whether SR-IOV Support can be disabled on this firmware.

Meanwhile, the user can try these unlock combos at the BIOS main screen:

1. **`Fn + Tab`** (most common on Tuxedo)
2. **`A`** key
3. **`Ctrl + F1`**
4. **`Fn + F2`**

If a combo works, new top-level tabs appear. The SR-IOV toggle is typically under *Advanced → PCI Subsystem Settings → SR-IOV Support* or *Chipset → PCIe Configuration*.

Also confirm *Above 4G Decoding* and *Re-Size BAR Support* are **Enabled**.

### Path 2 (LINUX-ONLY — fallback) — Disable SR-IOV via `setpci` + PCI rescan

Strategy: at very early boot, before `xe` binds, clear the SR-IOV "VF Enable" bit on the device and trigger a bus rescan so the kernel re-enumerates without VF BAR reservation. To be wrapped in a Makefile target (per project rule).

**Caveats:**
- Must run before `xe` claims the device — needs a systemd unit ordered before `systemd-modules-load.service`, OR an initramfs hook
- The aggregate VF BAR is reserved in the PCI core's *first* enumeration pass; a post-boot rescan may or may not free it depending on kernel version
- Not yet validated on kernel `6.17.0-118023-tuxedo`

**Sketch (do not run without testing):**

```bash
# /usr/local/sbin/disable-arc-sriov.sh
DEV=0000:0a:00.0
BRIDGE=0000:00:04.1

# Find SR-IOV capability offset (0x10 = SR-IOV Control register within the cap)
CAP=$(sudo lspci -vvv -s "$DEV" | awk '/Single Root I\/O Virtualization/{getline; print}' | grep -oE '\[[0-9a-f]+\]' | tr -d '[]')
# Clear VF Enable + Memory Space Enable bits
sudo setpci -s "$DEV" "$((0x${CAP}+0x10)).w=0000"

# Trigger rescan of bridge
echo 1 | sudo tee /sys/bus/pci/devices/$DEV/remove
echo 1 | sudo tee /sys/bus/pci/devices/$BRIDGE/rescan
```

Land this behind a Makefile target like `make disable-arc-sriov` plus a systemd unit `arc-disable-sriov.service` (Before=systemd-modules-load.service).

### Path 3 (WORK-AROUND for today) — Shrink Physical ReBAR

Reversible, no reboot, no BIOS, lets Ollama proceed today with a smaller host-mapped window:

```bash
# Possible values to try (in GB): 4, 8, 16
echo 4 > /sys/bus/pci/devices/0000:0a:00.0/resource2_resize  # 4 = 1 GB
echo 1 > /sys/bus/pci/devices/0000:0a:00.0/remove
echo 1 > /sys/bus/pci/devices/0000:00:04.1/rescan
```

Then verify with `sudo lspci -v -s 0a:00.0` — Region 2 should reappear at the smaller size, freeing the bridge alignment so it actually gets assigned.

Trade-off: lose unified 32 GB mapping; Ollama/SYCL bounce through host memory more often. Acceptable for benchmarking; not optimal for production.

To follow project convention, wrap as `make set-rebar-4g` / `make set-rebar-32g` targets.

---

## Cleanup of stale GRUB attempts (do regardless of path chosen)

The current `Makefile` `apply-kernel-fixes` target has uncommitted edits adding `xe.max_vfs=0` and `pci=realloc,hpmemsize=32G xe.force_probe=e223` — **none of which fix the issue**. The current `/etc/default/grub` cmdline is:

```
quiet splash iommu=soft swiotlb=524288 pci=realloc pcie_port_pm=off thunderbolt.pcie_aspm=0
```

That cmdline is fine; just don't run the stale `apply-kernel-fixes` target until it's rewritten. Suggested rewrite — once Path 1 or Path 2 is chosen — should ONLY contain validated arguments and stop re-introducing `pci=nosriov`.

---

## Decision pending

User to retry BIOS unlock combos and report back. Then choose Path 1 (BIOS), Path 2 (setpci hack), or Path 3 (shrink ReBAR).

---

## 2026-05-23 update — runtime resize is blocked, eGPU fully unusable

Confirmed by inspecting current boot dmesg:

1. `sysfs resource2_resize` write returns `EBUSY` because the sysfs guard requires the device to be removed from the PCI tree — but removing it deletes the sysfs path. Catch-22, kernel-sanctioned route is closed.
2. **The `xe` driver itself attempts the same resize at probe time** and gets the same `-EBUSY`:
   ```
   xe 0000:0a:00.0: [drm] Attempting to resize bar from 0MiB -> 32768MiB
   xe 0000:0a:00.0: [drm] Failed to resize BAR2 to 32768M (-EBUSY).
   xe 0000:0a:00.0: [drm] Running in SR-IOV PF mode
   xe 0000:0a:00.0: [drm] *ERROR* pci resource is not valid
   ```
   xe then drops the device. No driver bound → no `/dev/dri/card*` for the Arc Pro → **eGPU completely unusable for compute, not just degraded**.
3. **`Running in SR-IOV PF mode`** in the xe log confirms SR-IOV is the active blocker.

### Path 3 (Physical ReBAR resize) — VERDICT: not viable at runtime

The kernel sysfs guard blocks it. The xe driver hits the same guard, so even a successful raw write would need to survive the next PCI rescan.

### Path 2 update — only the setpci raw-write variant has any chance

Writing the Physical Resizable BAR Control register at extended config offset `0x438` directly via `setpci` *might* bypass the kernel guard, but the kernel still has to be coerced to re-read the new size. Risky on a live system; worth at most one careful attempt with the eGPU as the only consumer.

### Kernel-parameter-only fixes — VERDICT: none exist

- `pci=realloc=on` — kernel already attempts realloc 5+ times per boot and fails. No layout exists that fits two 32 GB BARs + small fries with alignment.
- `pci=resource_alignment=...` — forces alignment but doesn't shrink the requested 32 GB.
- `pci=nosriov` — not a real parameter.
- `pci=hpmemsize=...` / `hpmmiosize` / `hpmemprefsize` — hotplug bridge sizing, doesn't affect SR-IOV BAR reservation.

**The PCI core reserves VF BARs at enumeration time, before any driver loads, based purely on the SR-IOV capability fields advertised by the device. There is no kernel parameter or runtime knob to skip an SR-IOV capability that the device advertises.**

### Revised meantime options

1. **Wait for Tuxedo support** — the only clean path.
2. **Option A — setpci raw config-space write to `0x438`** — single careful attempt.
3. **Fall back to Radeon 780M iGPU + 48 GB allocated VRAM** for Ollama/SYCL meantime. Slower than the Arc Pro would be at full BAR, but Qwen 35B NVFP4 (~17 GB) fits comfortably, and the laptop has 96 GB host RAM.

---

## 2026-05-23 SECOND update — root cause is warm-reboot sticky SR-IOV state, fix is a cold boot

Journal evidence comparing boots:

| Boot | Time (May 22) | Cmdline | BAR 2 result |
|---|---|---|---|
| -26 | 09:12 → 15:04 | `pci=realloc pcie_port_pm=off thunderbolt.pcie_aspm=0` | **assigned at 0x7000000000 (32 GB)** ✅ |
| -25 | 15:04 → 15:50 | identical | **assigned at 0x6800000000 (32 GB)** ✅ |
| -24 | 16:03 → 16:42 | identical | **assigned at 0x7000000000 (32 GB)** ✅ |
| -23 | 16:43 onward | identical | **FAILED** — `can't assign; no space` |
| -22 .. 0 | ... | various | all failed |

**The boot -24 → -23 transition is only 13 seconds**, far too short for a full power cycle. That's a warm reboot, not a cold boot. From -23 onward every boot fails identically with the same cmdline that previously worked. → The trigger is the warm-reboot itself: the GPU's SR-IOV PF state persists across warm reboots, so the next boot enumerates with SR-IOV already "active" and the VF BAR reservation collides with PF BAR 2. Cold boots before -23 didn't have this stuck state.

### The fix: full cold boot with eGPU power-cycle

1. `sudo shutdown -h now`
2. Switch off the UT4G-BK7 enclosure at its power switch (or unplug it from mains)
3. Wait **30 seconds** for caps to discharge and SR-IOV controller state to reset on the Arc Pro
4. Power the eGPU back on first; wait for it to come up (fan, LEDs steady)
5. Power on the laptop

Verify with `sudo lspci -v -s 0a:00.0` — two memory lines, second one `size=32G`.

### Why earlier diagnoses missed this

- Looking at recent boots only (-5 .. 0) showed identical failures and pointed at SR-IOV / BAR alignment.
- The geometry analysis (two 32 GB BARs not fitting alongside small BARs) was *technically correct* for the state the device is currently in, but missed that this state is **sticky-since-the-warm-reboot at boot -23** rather than intrinsic.
- The kernel-parameter dead-ends section is still valid — those parameters indeed cannot fix the SR-IOV-active state. But a cold boot avoids needing them.

### Recommendation update

- Do the cold boot **first** before exploring further. It's the cheapest test, and the evidence strongly suggests it will work.
- If cold boot **doesn't** restore the 32 GB BAR, then the SR-IOV state is stuck in firmware/NVRAM and the prior analysis (BIOS unlock from Tuxedo / setpci raw write / iGPU fallback) applies.
- Going forward, **avoid `reboot` on this laptop** with the eGPU connected — prefer `shutdown -h` + power-cycle when bouncing the system. Consider a Makefile target `make cold-reboot-egpu` documenting the procedure.
