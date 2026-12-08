# sdk-tools (multi-versions) for JoIDE — binary repack from lzhiyong/android-sdk-tools
#
# These packages repackage the PREBUILT static aarch64 binaries published at
# https://github.com/lzhiyong/android-sdk-tools/releases (aapt2, aidl,
# zipalign, split-select, dexdump, adb, fastboot...), one package per
# Android build-tools version, so users can install exactly the version
# their project needs:  `pkg install sdk-tools-34`  (or 33, 35, 36, 37).
#
# Why prebuilt instead of our packages/aapt recipe: that recipe builds ONE
# version (16.0.0.4) from AOSP sources with a heavy C++ build (protobuf,
# googletest...). Multi-version would mean one 20+ min C++ build per
# version. The Lzhiyong zips are the same kind of binaries AndroidIDE ships
# (static ELF, NDK-built) and are public and stable — repacking them gives
# all versions in minutes.
#
# Binaries are fully STATIC (no libc++, no runtime deps), so they run inside
# the com.joide.app prefix with zero library issues.
TERMUX_PKG_HOMEPAGE=https://github.com/lzhiyong/android-sdk-tools
TERMUX_PKG_DESCRIPTION="Prebuilt static Android build-tools binaries (aapt, aapt2, aidl, zipalign, split-select, dexdump) from lzhiyong/android-sdk-tools"
TERMUX_PKG_LICENSE="Apache-2.0"
TERMUX_PKG_MAINTAINER="joDev12"
TERMUX_PKG_VERSION=35.0.2
TERMUX_PKG_SRCURL=https://github.com/lzhiyong/android-sdk-tools/releases/download/${TERMUX_PKG_VERSION}/android-sdk-tools-static-aarch64.zip
TERMUX_PKG_SHA256=db1cea2c4454d5f9c5a802646b2d1cf560b4ee7badbe23e51ab8e1881bb50fc2
TERMUX_PKG_NO_STRIP=true
TERMUX_PKG_NO_ELF_CLEANER=true
TERMUX_PKG_BUILD_IN_SRC=true
TERMUX_PKG_ON_DEVICE_BUILD_NOT_SUPPORTED=true
# Le zip Lzhiyong n'a PAS de dossier racine (première entrée = build-tools/aapt),
# ce qui casse termux_extract_src_archive (il fait mv du "dossier racine" vers
# $SRCDIR et obtient un fichier → "Not a directory", cf. run 47915496782).
# On télécharge et extrait donc nous-mêmes dans post_get_source.
TERMUX_PKG_SKIP_SRC_EXTRACT=true

termux_step_post_get_source() {
	local URL="https://github.com/lzhiyong/android-sdk-tools/releases/download/${TERMUX_PKG_VERSION}/android-sdk-tools-static-aarch64.zip"
	local ZIP_FILE="${TERMUX_PKG_CACHEDIR}/android-sdk-tools-static-aarch64-${TERMUX_PKG_VERSION}.zip"
	if [ ! -f "$ZIP_FILE" ]; then
		termux_download "$URL" "$ZIP_FILE" "$TERMUX_PKG_SHA256"
	fi
	unzip -q -o "$ZIP_FILE" -d "$TERMUX_PKG_SRCDIR"

	# Structures variables selon les releases Lzhiyong :
	#   34.0.3+ : build-tools/ et platform-tools/ à la racine du zip
	#   33.0.3  : tout est sous un dossier aarch64/
	# On normalise : si build-tools/ n'est pas à la racine de SRCDIR, on
	# remonte le contenu du dossier intermédiaire.
	if [ ! -d "${TERMUX_PKG_SRCDIR}/build-tools" ]; then
		local WRAP_DIR
		WRAP_DIR=$(find "${TERMUX_PKG_SRCDIR}" -maxdepth 2 -type d -name build-tools | head -n1)
		if [ -z "$WRAP_DIR" ]; then
			termux_error_exit "build-tools/ introuvable dans le zip ${TERMUX_PKG_VERSION}"
		fi
		local WRAP_ROOT="${WRAP_DIR%/build-tools}"
		mv "${WRAP_ROOT}/build-tools" "${TERMUX_PKG_SRCDIR}/build-tools"
		if [ -d "${WRAP_ROOT}/platform-tools" ]; then
			mv "${WRAP_ROOT}/platform-tools" "${TERMUX_PKG_SRCDIR}/platform-tools"
		fi
		# les autres binaires du dossier (protoc...) restent dans WRAP_ROOT,
		# ignorés volontairement : seuls build-tools et platform-tools nous
		# intéressent ici.
	fi
	ls "$TERMUX_PKG_SRCDIR"
}

termux_step_make_install() {
	# Binaries are prebuilt — just install them under a versioned dir so
	# several versions can coexist in $PREFIX/opt/android-sdk-tools/.
	local BIN_DIR="${TERMUX_PREFIX}/opt/android-sdk-tools/${TERMUX_PKG_VERSION}/build-tools"
	mkdir -p "${BIN_DIR}"
	install -Dm755 build-tools/* "${BIN_DIR}/"

	# Also install platform-tools binaries (adb, fastboot, sqlite3...)
	# under the versioned dir — same static binaries, versioned copies.
	local PT_DIR="${TERMUX_PREFIX}/opt/android-sdk-tools/${TERMUX_PKG_VERSION}/platform-tools"
	if [ -d platform-tools ]; then
		mkdir -p "${PT_DIR}"
		install -Dm755 platform-tools/* "${PT_DIR}/" 2>/dev/null || true
	fi

	# Expose the tools of THIS version under $PREFIX/bin with a version
	# suffix, so several versions can coexist:
	#   aapt2-34, aidl-34, zipalign-34, ...
	local ver_suffix="${TERMUX_PKG_VERSION%%.*}"
	local tool
	for tool in aapt aapt2 aidl zipalign split-select dexdump; do
		if [ -f "${BIN_DIR}/${tool}" ]; then
			ln -sf "${BIN_DIR}/${tool}" "${TERMUX_PREFIX}/bin/${tool}-${ver_suffix}"
		fi
	done
	for tool in adb fastboot; do
		if [ -f "${PT_DIR}/${tool}" ]; then
			ln -sf "${PT_DIR}/${tool}" "${TERMUX_PREFIX}/bin/${tool}-${ver_suffix}"
		fi
	done

	# And expose the unsuffixed names pointing to THIS version, so a
	# single `pkg install sdk-tools-34` gives plain `aapt2` too. If a
	# later version is installed its links overwrite these — last
	# installed version wins (simple and predictable).
	for tool in aapt aapt2 aidl zipalign split-select dexdump; do
		if [ -f "${BIN_DIR}/${tool}" ]; then
			ln -sf "${BIN_DIR}/${tool}" "${TERMUX_PREFIX}/bin/${tool}"
		fi
	done
	for tool in adb fastboot; do
		if [ -f "${PT_DIR}/${tool}" ]; then
			ln -sf "${PT_DIR}/${tool}" "${TERMUX_PREFIX}/bin/${tool}"
		fi
	done
}
