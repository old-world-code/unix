# The restoration has the assembler, bootstrap and filesystem builder.
RESTORATION_URL    := https://github.com/DoctorWkt/pdp7-unix.git
RESTORATION_COMMIT := 555eb30fc76b8fa29095d32eca9a43e9b1638288
RESTORATION        := build/pdp7-restoration

SIMH_URL    := https://github.com/open-simh/simh.git
SIMH_COMMIT := 87eb7d5e96f9ce0ee6ac183e20160e5c486b0712
SIMH        := build/simh

.PHONY: build-pdp7 boot-pdp7 fetch-restoration fetch-simh
build-pdp7: $(RESTORATION)/build/image.fs $(RESTORATION)/build/boot.rim $(SIMH)/BIN/pdp7

boot-pdp7: build-pdp7
	@tools/boot-pdp7 "$(abspath $(SIMH)/BIN/pdp7)" "$(RESTORATION)/build"

fetch-restoration:
	@mkdir -p build
	@tools/checkout $(RESTORATION_URL) $(RESTORATION_COMMIT) $(RESTORATION)

fetch-simh:
	@mkdir -p build
	@tools/checkout $(SIMH_URL) $(SIMH_COMMIT) $(SIMH)

$(RESTORATION)/build/image.fs $(RESTORATION)/build/boot.rim &: | fetch-restoration
	@perl -MDateTime -e 1 2>/dev/null || { printf 'The historical build needs Perl with DateTime. See README.md.\n' >&2; exit 1; }
	+$(MAKE) -j1 -C $(RESTORATION) CC="$(CC)" CCARGS='-std=gnu89 -Wno-multichar -Wno-implicit'

$(SIMH)/BIN/pdp7: | fetch-simh
	+$(MAKE) -C $(SIMH) pdp7 LDFLAGS_O=-lm
