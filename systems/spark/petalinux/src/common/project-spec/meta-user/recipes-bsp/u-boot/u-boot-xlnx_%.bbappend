FILESEXTRAPATHS_prepend := "${THISDIR}/files:"

SRC_URI += "file://platform-top.h"
SRC_URI += "file://platform-auto.h"

# Apply after PetaLinux's generated config.cfg, which disables networking
# when it cannot identify a supported Ethernet controller in the XSA.
SRC_URI_append = " file://spark-network.cfg"
