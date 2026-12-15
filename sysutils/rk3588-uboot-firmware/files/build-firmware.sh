#!/bin/sh
set -eu

PORT_FILES=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
: "${BUILDER_ROOT:?set BUILDER_ROOT to the RK3588 builder checkout}"
# fail MESSAGE
# Input: error text in "$*"; no required global variables.
# Input example: fail "BOARD is required"
# Output: writes "<script>: MESSAGE" to stderr and exits with status 1.
# Output example: build-firmware.sh: BOARD is required
fail()
{
	echo "${0##*/}: $*" >&2
	exit 1
}

# validate_invocation
# Input: destination directory "$1" and BOARD from builder.conf.
# Input example: validate_invocation /work/firmware/16m
# Output: returns 0 for a selected board and a new destination directory.
# Output example: no stdout and status 0
validate_invocation()
{
	[ -n "${BOARD}" ] || fail "BOARD is required"
	[ "$#" -eq 1 ] || {
		echo "usage: ${0##*/} OUTPUT_DIRECTORY" >&2
		exit 1
	}
	[ ! -e "$1" ] || fail "output directory already exists: $1"
}

# configure_firmware_layout
# Input: global FIRMWARE_MIB, BOARD, UBOOT_VERSION, WORK_ROOT and logo settings.
# Input example: FIRMWARE_MIB=16 BOARD=nanopc-t6-lts
# Output: calculates firmware offsets and initializes output/work globals.
# Output example: ENV_OFFSET_HEX=0xf80000
configure_firmware_layout()
{
	case "${FIRMWARE_MIB}" in
	16|32) ;;
	*) fail "firmware size must be 16 or 32 MiB" ;;
	esac

	FIRMWARE_BYTES=$((FIRMWARE_MIB * 1024 * 1024))
	ENV_OFFSET=$((FIRMWARE_BYTES - 512 * 1024))
	ENV_OFFSET_REDUND=$((ENV_OFFSET + 64 * 1024))
	if [ "${FIRMWARE_LAYOUT:-}" = unified-preview ] ||
	    [ "${FIRMWARE_LAYOUT:-}" = unified-update ] ||
	    [ "${FIRMWARE_LAYOUT:-}" = unified-v3 ]; then
		. "${PORT_FILES}/unified-layout.conf"
		if [ "${FIRMWARE_LAYOUT}" = unified-v3 ]; then
			FIT_OFFSET=$((0x200000))
		fi
	fi
	ENV_OFFSET_HEX=$(printf '0x%x' "${ENV_OFFSET}")
	ENV_OFFSET_REDUND_HEX=$(printf '0x%x' "${ENV_OFFSET_REDUND}")
	LOGO_BMP=${LOGO_BMP:-${UBOOT_LOGO_BMP}}
}

# validate_build_inputs
# Input: U-Boot paths, source selection and tool globals from builder.conf.
# Input example: UBOOT_BRANCH=yuri/rk3588 CROSS_COMPILE=aarch64-none-elf-
# Output: validates files/tools/source and sets source and logo globals.
# Output example: SOURCE_BRANCH=yuri/rk3588 and LOGO_CONFIG=--enable
validate_build_inputs()
{
	# Convert the configured logo policy into scripts/config arguments.
	case "${UBOOT_LOGO_ENABLE}" in
	YES)
		LOGO_CONFIG=--enable
		;;
	NO)
		LOGO_CONFIG=--disable
		;;
	*)
		fail "UBOOT_LOGO_ENABLE must be YES or NO"
		;;
	esac

	# Verify configured input files and source-selection values.
	for file in "${UBOOT_BL31}" "${UBOOT_ROCKCHIP_TPL}" "${LOGO_BMP}" \
	    "${FREEBSD_DTS}"; do
		[ -f "${file}" ] || fail "missing input: ${file}"
	done
	[ -n "${UBOOT_BRANCH}${UBOOT_COMMIT}" ] ||
	    fail "UBOOT_BRANCH or UBOOT_COMMIT is not configured"
	[ -n "${UBOOT_DEFCONFIG}" ] || fail "UBOOT_DEFCONFIG is not configured"
	[ -n "${UBOOT_LOGO_CONFIG}" ] || fail "UBOOT_LOGO_CONFIG is not configured"
	[ -n "${UBOOT_BINARY_MARKER}" ] ||
	    fail "UBOOT_BINARY_MARKER is not configured"
	[ -n "${UBOOT_FIRMWARE_COMPAT}" ] ||
	    fail "UBOOT_FIRMWARE_COMPAT is not configured"
	[ -d "${UBOOT_SRC_DIR}" ] || fail "missing source: ${UBOOT_SRC_DIR}"
	for overlay in "${UBOOT_SOURCE_FILES_DIR}" "${UBOOT_VARIANT_FILES_DIR}"; do
		[ -z "${overlay}" ] || [ -d "${overlay}" ] ||
		    fail "missing U-Boot source files: ${overlay}"
	done
	[ -z "${FIRMWARE_PATCH_DIR}" ] ||
	    [ -d "${FIRMWARE_PATCH_DIR}" ] ||
	    fail "missing U-Boot patch directory: ${FIRMWARE_PATCH_DIR}"

	# Check every host tool and Python module before creating work directories.
	for cmd in awk bison cp dd grep gmake git mktemp od pkg python3 sha256 \
	    stat swig tar tr wc; do
		command -v "${cmd}" >/dev/null 2>&1 || fail "missing command: ${cmd}"
	done
	command -v "${CROSS_COMPILE}gcc" >/dev/null 2>&1 ||
	    fail "missing compiler: ${CROSS_COMPILE}gcc"
	python_package_prefix=$(python3 -V 2>&1 | \
	    awk -F '[ .]' '{ print "py" $2 $3 }')
	case "${python_package_prefix}" in
	py[0-9]*) ;;
	*) fail "cannot determine the python3 package prefix" ;;
	esac
	for python_package in pyelftools setuptools more-itertools; do
		pkg info -e "${python_package_prefix}-${python_package}-*" ||
		    fail "missing Python package: ${python_package_prefix}-${python_package}"
	done

	# Pin the build to the configured clean branch or exact commit.
	SOURCE_COMMIT=$(git -C "${UBOOT_SRC_DIR}" rev-parse HEAD)
	SOURCE_BRANCH=$(git -C "${UBOOT_SRC_DIR}" symbolic-ref --short HEAD \
	    2>/dev/null || echo detached)
	if [ -n "${UBOOT_COMMIT}" ]; then
		EXPECTED_COMMIT=$(git -C "${UBOOT_SRC_DIR}" rev-parse \
	    "${UBOOT_COMMIT}^{commit}")
		[ "${SOURCE_COMMIT}" = "${EXPECTED_COMMIT}" ] ||
		    fail "unexpected source commit: ${SOURCE_COMMIT}"
	elif [ "${SOURCE_BRANCH}" != "${UBOOT_BRANCH}" ]; then
		fail "unexpected source branch: ${SOURCE_BRANCH}"
	fi
	[ -z "$(git -C "${UBOOT_SRC_DIR}" status --porcelain)" ] ||
	    fail "source tree is not clean: ${UBOOT_SRC_DIR}"
}

# Input: WORK and WORK_ROOT from prepare_workspace.
# Output: moves the temporary source and objects out of active work.
cleanup()
{
	archive=${HOME}/ready-to-delete
	if [ "${FIRMWARE_LAYOUT:-}" = unified-preview ]; then
		archive=${WORK_ROOT}/retired
	fi
	mkdir -p "${archive}"
	mv "${WORK}" \
	    "${archive}/${WORK##*/}-$(date +%Y%m%d-%H%M%S)-$$"
}

# Input: destination directory "$1" and configured WORK_ROOT.
# Input example: prepare_workspace /work/firmware/16m
# Output: creates the private Port bundle directory and initializes build paths.
prepare_workspace()
{
	OUT=$1
	mkdir -p "${WORK_ROOT}/tmp" "${OUT}"
	WORK=$(mktemp -d "${WORK_ROOT}/tmp/${BOARD}-uboot.XXXXXX")
	trap cleanup EXIT
	trap 'exit 1' INT TERM

	BUILD_DIR=${WORK}/build
	BUILD_SOURCE_DIR=${UBOOT_SRC_DIR}
	BUILD_SOURCE_COMMIT=${SOURCE_COMMIT}
}

# prepare_build_source
# Input: clean UBOOT_SRC_DIR with optional board overlay and patch directory.
# Input example: UBOOT_SOURCE_FILES_DIR=<PORT_FILES>/boards/g98/u-boot/files
# Output: sets BUILD_SOURCE_DIR/BUILD_SOURCE_COMMIT to the exact build tree.
# Output example: BUILD_SOURCE_DIR=<WORK>/source with a reproducible overlay commit
prepare_build_source()
{
	if [ -n "${UBOOT_SOURCE_FILES_DIR}${UBOOT_VARIANT_FILES_DIR}${FIRMWARE_PATCH_DIR}" ]; then
		# Clone the pinned source and overlay board-owned files without changing src/.
		BUILD_SOURCE_DIR=${WORK}/source
		git clone --quiet --shared --no-checkout "${UBOOT_SRC_DIR}" \
		    "${BUILD_SOURCE_DIR}"
		git -C "${BUILD_SOURCE_DIR}" checkout --quiet --detach \
		    "${SOURCE_COMMIT}"
		for overlay in "${UBOOT_SOURCE_FILES_DIR}" "${UBOOT_VARIANT_FILES_DIR}"; do
			[ -n "${overlay}" ] || continue
			(cd "${overlay}" && tar -cpf - .) |
			    (cd "${BUILD_SOURCE_DIR}" && tar -xpf -)
		done
		if [ -n "${FIRMWARE_PATCH_DIR}" ]; then
			for patch_file in "${FIRMWARE_PATCH_DIR}"/*.patch; do
				[ -f "${patch_file}" ] || fail "missing U-Boot patches: ${FIRMWARE_PATCH_DIR}"
				echo "Applying U-Boot patch: ${patch_file##*/}"
				git -C "${BUILD_SOURCE_DIR}" apply "${patch_file}" ||
				    fail "cannot apply U-Boot patch: ${patch_file}"
			done
		fi
		if [ -n "$(git -C "${BUILD_SOURCE_DIR}" status --porcelain)" ]; then
			# Commit the overlay with the source timestamp for reproducible metadata.
			SOURCE_COMMIT_DATE=$(git -C "${UBOOT_SRC_DIR}" show -s \
			    --format=%cI "${SOURCE_COMMIT}")
			git -C "${BUILD_SOURCE_DIR}" add -A
			env GIT_AUTHOR_DATE="${SOURCE_COMMIT_DATE}" \
			    GIT_COMMITTER_DATE="${SOURCE_COMMIT_DATE}" \
			    git -C "${BUILD_SOURCE_DIR}" \
			    -c user.name=Yuri -c user.email=am910021@gmail.com \
			    commit --quiet -m "builder: apply ${BOARD} source overlay"
			BUILD_SOURCE_COMMIT=$(git -C "${BUILD_SOURCE_DIR}" rev-parse HEAD)
		fi
	fi
}

# build_u_boot
# Input: BUILD_SOURCE_DIR/BUILD_DIR and configured toolchain, firmware and logo globals.
# Input example: UBOOT_DEFCONFIG=nanopc-t6-lts-rk3588_defconfig JOBS=16
# Output: creates and validates the required U-Boot build artifacts.
# Output example: <BUILD_DIR>/idbloader.img, u-boot.itb and u-boot-rockchip-spi.bin
build_u_boot()
{
	# Generate the board defconfig, then apply builder-controlled options.
	gmake -C "${BUILD_SOURCE_DIR}" O="${BUILD_DIR}" \
	    CROSS_COMPILE="${CROSS_COMPILE}" "${UBOOT_DEFCONFIG}"
	"${BUILD_SOURCE_DIR}/scripts/config" --file "${BUILD_DIR}/.config" \
	    --disable TOOLS_MKEFICAPSULE
	"${BUILD_SOURCE_DIR}/scripts/config" --file "${BUILD_DIR}/.config" \
	    --set-val ENV_OFFSET "${ENV_OFFSET_HEX}" \
	    --set-val ENV_OFFSET_REDUND "${ENV_OFFSET_REDUND_HEX}"
	if [ "${FIRMWARE_LAYOUT:-}" = unified-preview ] ||
	    [ "${FIRMWARE_LAYOUT:-}" = unified-update ] ||
	    [ "${FIRMWARE_LAYOUT:-}" = unified-v3 ]; then
		"${BUILD_SOURCE_DIR}/scripts/config" --file "${BUILD_DIR}/.config" \
		    --set-val SYS_MMCSD_RAW_MODE_U_BOOT_SECTOR "$(printf '0x%x' "$((FIT_OFFSET / 512))")" \
		    --set-val SYS_SPI_U_BOOT_OFFS "$(printf '0x%x' "${FIT_OFFSET}")"
		if [ "${FIRMWARE_LAYOUT}" != unified-preview ]; then
			"${BUILD_SOURCE_DIR}/scripts/config" --file "${BUILD_DIR}/.config" \
			    --enable RK3588_FREEBSD_SPI_UPDATE
		else
			"${BUILD_SOURCE_DIR}/scripts/config" --file "${BUILD_DIR}/.config" \
			    --disable RK3588_FREEBSD_SPI_UPDATE
		fi
	fi
	[ -z "${UBOOT_FIRMWARE_COMPAT}" ] ||
	    "${BUILD_SOURCE_DIR}/scripts/config" --file "${BUILD_DIR}/.config" \
	    --set-str RK3588_FREEBSD_SPI_COMPAT "${UBOOT_FIRMWARE_COMPAT}" \
	    --set-val RK3588_FREEBSD_SPI_LAYOUT_MIB "${FIRMWARE_MIB}"
	"${BUILD_SOURCE_DIR}/scripts/config" --file "${BUILD_DIR}/.config" \
	    "${LOGO_CONFIG}" "${UBOOT_LOGO_CONFIG}"
	gmake -C "${BUILD_SOURCE_DIR}" O="${BUILD_DIR}" \
	    CROSS_COMPILE="${CROSS_COMPILE}" olddefconfig

	gmake -C "${BUILD_SOURCE_DIR}" O="${BUILD_DIR}" \
	    CROSS_COMPILE="${CROSS_COMPILE}" scripts_dtc
	build_freebsd_dtb

	# Compile SPL, U-Boot and the Rockchip MMC/SPI firmware inputs.
	gmake -C "${BUILD_SOURCE_DIR}" O="${BUILD_DIR}" \
	    CROSS_COMPILE="${CROSS_COMPILE}" \
	    BL31="${UBOOT_BL31}" ROCKCHIP_TPL="${UBOOT_ROCKCHIP_TPL}" \
	    RK3588_OS_DTB="${OUT}/freebsd-runtime.dtb" \
	    -j"${JOBS}"

	# Fail before packaging if any required build artifact is absent.
	for file in idbloader.img u-boot.itb u-boot.bin u-boot.dtb .config; do
		[ -f "${BUILD_DIR}/${file}" ] ||
		    fail "build did not produce: ${file}"
	done
	[ -f "${BUILD_DIR}/u-boot-rockchip-spi.bin" ] ||
	    fail "build did not produce: u-boot-rockchip-spi.bin"
}

# build_freebsd_dtb
# Input: FREEBSD_DTS, CROSS_COMPILE, BUILD_SOURCE_DIR, BUILD_DIR, WORK and OUT.
# Input example: FREEBSD_DTS=<PORT_FILES>/boards/g98/dts/rk3588-g98-freebsd.dts
# Output: preprocesses and compiles the FreeBSD runtime device tree.
# Output example: <OUT>/freebsd-runtime.dtb
build_freebsd_dtb()
{
	# Preprocess the FreeBSD DTS with the U-Boot/Linux DTS include tree.
	FREEBSD_DTS_PP=${WORK}/${BOARD}-freebsd.pp.dts
	"${CROSS_COMPILE}gcc" -E -nostdinc -undef -D__DTS__ \
	    -x assembler-with-cpp \
	    -I"${BUILD_SOURCE_DIR}/dts/upstream/src/arm64/rockchip" \
	    -I"${BUILD_SOURCE_DIR}/dts/upstream/src/arm64" \
	    -I"${BUILD_SOURCE_DIR}/dts/upstream/src" \
	    -I"${BUILD_SOURCE_DIR}/dts/upstream/include" \
	    "${FREEBSD_DTS}" > "${FREEBSD_DTS_PP}"
	"${BUILD_DIR}/scripts/dtc/dtc" -@ -I dts -O dtb \
	    -Wno-unique_unit_address -Wunique_unit_address_if_enabled \
	    -o "${OUT}/freebsd-runtime.dtb" "${FREEBSD_DTS_PP}"
}

# stage_build_artifacts
# Input: BUILD_DIR, LOGO_BMP and OUT paths.
# Input example: OUT=/work/tmp/g98-uboot-2026.10-16m.abcd
# Output: copies raw U-Boot, configs, DTBs, logo and SPI image into OUT.
# Output example: <OUT>/u-boot.bin and <OUT>/u-boot-rockchip-spi.bin
stage_build_artifacts()
{
	# Copy immutable build inputs needed for packaging and later provenance review.
	cp -p "${BUILD_DIR}/idbloader.img" "${OUT}/idbloader.img"
	cp -p "${BUILD_DIR}/u-boot.itb" "${OUT}/u-boot.itb"
	cp -p "${BUILD_DIR}/u-boot.bin" "${OUT}/u-boot.bin"
	cp -p "${BUILD_DIR}/u-boot.dtb" "${OUT}/uboot-control.dtb"
	cp -p "${BUILD_DIR}/.config" "${OUT}/u-boot.config"
	cp -p "${LOGO_BMP}" "${OUT}/logo.bmp"
	SPI_FIRMWARE_FILE=u-boot-rockchip-spi.bin
	cp -p "${BUILD_DIR}/${SPI_FIRMWARE_FILE}" "${OUT}/${SPI_FIRMWARE_FILE}"
}

# assemble_firmware_images
# Input: staged artifacts plus firmware size, board, marker and compatibility globals.
# Input example: BOARD=g98 FIRMWARE_MIB=16 UBOOT_FIRMWARE_COMPAT=G98:SPI:16M
# Output: validates layout and writes complete MMC/SPI images and update payloads.
# Output example: <OUT>/g98-uboot-16m-mmc.bin and firmware-update-spi.bin
assemble_firmware_images()
{
	sh "${PORT_FILES}/assemble-firmware-images.sh" \
	    "${OUT}" "${FIRMWARE_MIB}" "${UBOOT_LOGO_ENABLE}" \
	    "${BOARD}" "${UBOOT_BINARY_MARKER}" "${UBOOT_FIRMWARE_COMPAT}"
}

# write_build_info
# Input: source/build/toolchain/board globals from the completed build.
# Input example: BOARD=nanopc-t6-lts SOURCE_BRANCH=yuri/rk3588
# Output: writes human-readable provenance to BUILD-INFO.txt.
# Output example: <OUT>/BUILD-INFO.txt
write_build_info()
{
	# Record the exact inputs used to create this bundle.
	cat > "${OUT}/BUILD-INFO.txt" <<EOF
Generated: $(date -u '+%Y-%m-%d %H:%M:%S UTC')
Builder root: ${BUILDER_ROOT}
Board: ${BOARD}
U-Boot source: ${UBOOT_SRC_DIR}
Source branch: ${SOURCE_BRANCH}
Source commit: ${SOURCE_COMMIT}
Build source commit: ${BUILD_SOURCE_COMMIT}
Source files: ${UBOOT_SOURCE_FILES_DIR:-none}
BL31: ${UBOOT_BL31}
Rockchip TPL: ${UBOOT_ROCKCHIP_TPL}
Cross compile: ${CROSS_COMPILE}
Jobs: ${JOBS}
Logo: ${LOGO_BMP}
Logo enabled: ${UBOOT_LOGO_ENABLE}
FreeBSD DTS: ${FREEBSD_DTS}
Firmware MMC image: ${BOARD}-uboot-${FIRMWARE_MIB}m-mmc.bin
Firmware SPI image: ${BOARD}-uboot-${FIRMWARE_MIB}m-spi.bin
Firmware size: ${FIRMWARE_MIB} MiB
EOF
	if [ "${FIRMWARE_LAYOUT:-}" = unified-preview ]; then
		echo 'Layout preview: complete images only; firmware updater disabled' >> "${OUT}/BUILD-INFO.txt"
	else
		cat >> "${OUT}/BUILD-INFO.txt" <<'EOF'
Firmware update MMC image: firmware-update-mmc.bin
Firmware update SPI image: firmware-update-spi.bin
Firmware update request: uboot-spi-update.request
EOF
	fi
}

# write_checksums
# Input: complete artifact bundle in OUT and global BOARD/FIRMWARE_MIB/SPI_FIRMWARE_FILE.
# Input example: OUT=/work/tmp/nanopc-t6-lts-uboot-2026.10-16m.abcd
# Output: writes SHA256SUMS covering every published artifact.
# Output example: <OUT>/SHA256SUMS
write_checksums()
{
	# Hash from inside OUT so checksum entries remain relative and portable.
	(
		cd "${OUT}"
		set --
		case "${FIRMWARE_LAYOUT:-}" in
		unified-preview) ;;
		*) set -- firmware-update-mmc.bin firmware-update-spi.bin uboot-spi-update.request ;;
		esac
		sha256 idbloader.img u-boot.itb u-boot.bin u-boot.config \
		    uboot-control.dtb freebsd-runtime.dtb \
		    logo.bmp logo.img \
		    "${BOARD}-uboot-${FIRMWARE_MIB}m-mmc.bin" \
		    "${BOARD}-uboot-${FIRMWARE_MIB}m-spi.bin" \
		    "$@" \
		    ${SPI_FIRMWARE_FILE} \
		    FIRMWARE-LAYOUT.txt BUILD-INFO.txt > SHA256SUMS
	)
}

# Input: destination directory "$1" and Builder/board configuration.
# Input example: BOARD=g98-v2 sh build-firmware.sh /work/firmware/16m
# Output: a complete, checksummed MMC/SPI bundle for Ports staging.
main()
{
	. "${BUILDER_CONFIG:-${BUILDER_ROOT}/builder.conf}"
	validate_invocation "$@"
	board_config=${PORT_FILES}/boards/${BOARD}/firmware.conf
	[ -r "${board_config}" ] || fail "missing firmware board profile: ${board_config}"
	. "${board_config}"
	JOBS=${JOBS:-$(sysctl -n hw.ncpu 2>/dev/null || echo 4)}
	UBOOT_SOURCE_FILES_DIR=${UBOOT_SOURCE_FILES_DIR:-}
	UBOOT_VARIANT_FILES_DIR=${UBOOT_VARIANT_FILES_DIR:-}
	UBOOT_LOGO_BMP=${UBOOT_LOGO_BMP:-${PORT_FILES}/boards/logo.bmp}
	UBOOT_LOGO_CONFIG=${UBOOT_LOGO_CONFIG:-RK3588_FREEBSD_SHOW_LOGO}
	board_identity=$(printf '%s' "${BOARD}" | LC_ALL=C tr '[:lower:]' '[:upper:]')
	UBOOT_FIRMWARE_COMPAT=${UBOOT_FIRMWARE_COMPAT:-${board_identity}:SPI:${FIRMWARE_MIB}M}
	if [ "${FIRMWARE_LAYOUT:-}" = unified-update ] ||
	    [ "${FIRMWARE_LAYOUT:-}" = unified-v3 ]; then
		if [ "${FIRMWARE_LAYOUT}" = unified-v3 ]; then
			layout_id=LAYOUT3
		else
			layout_id=LAYOUT2
		fi
		UBOOT_FIRMWARE_COMPAT="${UBOOT_FIRMWARE_COMPAT%%:*}-${layout_id}:${UBOOT_FIRMWARE_COMPAT#*:}"
	fi
	configure_firmware_layout
	validate_build_inputs
	prepare_workspace "$1"
	prepare_build_source
	build_u_boot
	stage_build_artifacts
	assemble_firmware_images
	write_build_info
	write_checksums
}

main "$@"
