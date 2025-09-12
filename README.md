# Proxmox 9 GPU Passthrough Guide for AMD Ryzen AI Max+ 395 (Strix Halo / 8060S)

# 🧠 Strix Halo GPU Passthrough on Proxmox 9 (AI Max+ 395)

![Proxmox Version](https://img.shields.io/badge/Proxmox-9.x-blue)
![GPU](https://img.shields.io/badge/GPU-Strix%20Halo%208060S-orange)
![License](https://img.shields.io/badge/License-MIT-green)
![Status](https://img.shields.io/badge/Status-Tested%20on%20GMKtec%20Evo--X2-success)

This guide walks through setting up GPU passthrough for AMD Strix Halo (AI Max+ 395) on Proxmox VE 9.x. It includes ROM injection, IOMMU isolation, and full VM configuration for Windows 11 guests.

Tested on: **GMKtec Evo-X2**  
Applies to: **Any system with AMD Ryzen AI Max+ 395 (Strix Halo)**

⚠️ **Note**: GPU passthrough may stop working if the VM is rebooted. A full Proxmox host reboot is required to restore functionality.

---

## 📦 Required Files

- **ROMs**: [vbios_8060s.bin](https://github.com/Uhh-IDontKnow/Proxmox_AMD_AI_Max_395_Radeon_8060s_GPU_Passthrough/blob/main/vbios_8060s.bin), [AMDGopDriver.rom](https://github.com/Uhh-IDontKnow/Proxmox_AMD_AI_Max_395_Radeon_8060s_GPU_Passthrough/blob/main/AMDGopDriver.rom) — upload to `/usr/share/kvm/` with scp
- **VirtIO ISO**: [virtio-win-0.1.271.iso](https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/archive-virtio/)
- **Windows Drivers**:  
  👉 [AMD Ryzen AI Max+ 395 Official Driver Package](https://www.amd.com/en/support/downloads/drivers.html/processors/ryzen/ryzen-ai-max-series/amd-ryzen-ai-max-plus-395.html)

---

## ⚙️ BIOS Prerequisite

Before making any OS-level changes, **enter your system BIOS/UEFI** and ensure the following are enabled:

- **IOMMU** or **AMD-Vi**  
- **SVM (Secure Virtual Machine)**  
- **UEFI Boot Mode**

These settings are typically found under *Advanced → CPU Configuration* or *Chipset → IOMMU*. Save and reboot before proceeding.

---

## 🛠️ Step-by-Step Setup

### 1. Enable IOMMU in GRUB

Edit `/etc/default/grub`:

```bash
GRUB_CMDLINE_LINUX_DEFAULT="quiet amd_iommu=on iommu=pt initcall_blacklist=sysfb_init"
```

Update GRUB:

```bash
update-grub
```

---

### 2. Bind GPU to VFIO

Create `/etc/modeprobe.d/vfio.conf`:

```bash
options vfio-pci ids=1002:1586,1002:1640,1022:15e3 disable_vga=1
```

---

### 3. Blacklist Host Drivers

Edit `/etc/modeprobe.d/blacklist.conf`:

```bash
blacklist amdgpu
blacklist radeon
blacklist snd_hda_intel
```

---

### 4. Update Initramfs and Reboot

```bash
update-initramfs -u -k all
reboot
```

---

### 5. Verify VFIO Binding

```bash
dmesg | grep -i vfio
```

Look for lines indicating the GPU and audio devices are bound to vfio-pci

---

### 6. Confirm IOMMU Isolation

```bash
find /sys/kernel/iommu_groups/ -type l
```

---

### 7. VM Configuration Example

Edit your Proxmox VM config at `/etc/pve/qemu-server/<VMID>.conf. 

```Ini
balloon: 0
bios: ovmf
boot: order=ide2;sata0;net0
cores: 24
cpu: host
efidisk0: local-lvm:vm-100-disk-0,efitype=4m,pre-enrolled-keys=1,size=4M
hostpci0: 0000:c6:00.0,pcie=1,romfile=vbios_8060s.bin,x-vga=1
hostpci1: 0000:c6:00.1,pcie=1,romfile=AMDGopDriver.rom
hostpci2: 0000:c6:00.6,pcie=1
ide2: local:iso/virtio-win-0.1.271.iso,media=cdrom
machine: pc-q35-9.2+pve1,viommu=virtio
memory: 32768
name: Windows
net0: virtio=xx:xx:xx:xx:xx:xx,bridge=vmbr0
ostype: win11
sata0: local-lvm:vm-100-disk-1,size=200G
scsihw: virtio-scsi-single
sockets: 1
tpmstate0: local-lvm:vm-100-disk-2,size=4M,version=v2.0
```

⚠️ **Important**: You must pass through all three devices:  
- GPU (c6:00.0)  
- GPU audio (c6:00.1)  
- HD Audio (c6:00.6)

`cpu:host` is needed to avoid error 43 on the device in Windows

---

### 🧪 Validation 

`dmesg | grep -i amd`

and

`dmesg | grep -i vfio`

Confirms:
- IOMMU initialized
- Nested virtualization enabled
- AMD-Vi interrupt remapping active

---

### 8. Install Windows and Drivers

Use a Windows 11 ISO. After installation, install VirtIO drivers from `virtio-win` ISO.

Then download AMD drivers specifically for the Ryzen AI Max+ 395 from:

👉 https://www.amd.com/en/support/downloads/drivers.html/processors/ryzen/ryzen-ai-max-series/amd-ryzen-ai-max-plus-395.html

Other driver packages will fail.

---

### Verify Audio and GPU

In Windows:

- Open Device Manager → GPU should show correctly without Code 43.  
- Audio devices should appear in the Volume Mixer.  
- If missing, verify `c6:00.6` is passed through.  

Test playback to confirm functionality.

## Notes

- If you reboot the VM, passthrough will usually break until you reboot the Proxmox host.  
- This guide was tested on GMKtec Evo-X2 with Strix Halo 8060S GPU, but should apply to other Ryzen AI Max+ 395 systems.

---

### Optional “Easy Button” Bash Script

Create `setup-passthrough.sh`:

```bash
#!/bin/bash
echo "Setting GRUB options..."
sed -i 's/GRUB_CMDLINE_LINUX_DEFAULT=.*/GRUB_CMDLINE_LINUX_DEFAULT="quiet amd_iommu=on iommu=pt initcall_blacklist=sysfb_init"/' /etc/default/grub
update-grub

echo "Creating VFIO config..."
echo 'options vfio-pci ids=1002:1586,1002:1640,1022:15e3 disable_vga=1' > /etc/modprobe.d/vfio.conf

echo "Blacklisting drivers..."
cat <<EOF > /etc/modprobe.d/blacklist.conf
blacklist amdgpu
blacklist radeon
blacklist snd_hda_intel
EOF

echo "Updating initramfs..."
update-initramfs -u -k all

echo "Done. Please reboot to apply changes."
```

Make it executable:

```bash
chmod +x setup-passthrough.sh
```

---

### 📘 License

This project is licensed under the MIT License, See the `LICENSE` file for details

---

### 🤝 Contributions
Pull requests welcome! If you’ve validated this on other Strix Halo systems or discovered quirks, feel free to fork and improve.
