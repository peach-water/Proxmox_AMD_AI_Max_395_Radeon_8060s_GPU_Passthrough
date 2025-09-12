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
