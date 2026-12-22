################################################################################
#
# perfetto
#
################################################################################

PERFETTO_VERSION = 94182a3dcb832f85f16f14f5788e9e93e4b5425e
PERFETTO_SITE = https://github.com/google/perfetto.git
PERFETTO_SITE_METHOD = git
PERFETTO_LICENSE = Apache-2.0
PERFETTO_LICENSE_FILES = LICENSE
PERFETTO_PATCH_DIRS = $(PERFETTO_PKGDIR)/patches

# Perfetto pins its third-party source dependencies and host GN/Ninja versions
# in tools/install-build-deps. Fetch those without the upstream Clang toolchain
# or Debian target sysroots.
define PERFETTO_CONFIGURE_CMDS
	cd $(@D) && python3 tools/install-build-deps --no-toolchain --no-dev-tools --no-test-data
	cd $(@D) && python3 tools/install-build-deps --no-dev-tools --no-test-data \
		--filter third_party/gn.zip --filter third_party/ninja/ninja
endef

PERFETTO_GN_HOST_ARGS = \
	is_debug=false \
	is_clang=false \
	is_hermetic_clang=false \
	is_system_compiler=true \
	use_custom_libcxx=false \
	skip_buildtools_check=true \
	cc="$(HOSTCC_NOCCACHE)" \
	cxx="$(HOSTCXX_NOCCACHE)" \
	ar="$(HOSTAR)" \
	linker="" \
	sysroot=""

ifeq ($(BR2_PACKAGE_PERFETTO_SDK),y)
PERFETTO_INSTALL_STAGING = YES

# Match the upstream C++ amalgamation configuration. GN/Ninja build native
# code generators; the generated SDK is compiled with Buildroot's target GCC.
PERFETTO_GN_SDK_ARGS = $(PERFETTO_GN_HOST_ARGS) \
	enable_perfetto_ipc=true \
	enable_perfetto_zlib=true \
	enable_perfetto_zstd=true \
	enable_perfetto_re2=true \
	enable_perfetto_pcre2=false \
	is_perfetto_build_generator=true \
	is_perfetto_embedder=true \
	perfetto_amalgamated_sdk=true \
	perfetto_enable_git_rev_version_header=true

define PERFETTO_BUILD_SDK
	cd $(@D) && python3 tools/gen_amalgamated --sdk cpp --out buildroot-sdk --keep \
		--gn_args='$(PERFETTO_GN_SDK_ARGS)' \
		--output sdk/perfetto
	$(TARGET_CXX) $(TARGET_CXXFLAGS) -std=c++17 -DNDEBUG -fPIC -pthread \
		-DPERFETTO_SDK_SHLIB_IMPLEMENTATION -shared $(TARGET_LDFLAGS) \
		-Wl,-soname,libperfetto.so -Wl,-z,defs $(@D)/sdk/perfetto.cc \
		-o $(@D)/sdk/libperfetto.so -ldl
endef

define PERFETTO_INSTALL_SHARED
	$(INSTALL) -D -m 0755 $(@D)/sdk/libperfetto.so $(1)/usr/lib/libperfetto.so
endef

define PERFETTO_INSTALL_STAGING_CMDS
	$(INSTALL) -D -m 0644 $(@D)/sdk/perfetto.h $(STAGING_DIR)/usr/include/perfetto.h
	$(call PERFETTO_INSTALL_SHARED,$(STAGING_DIR))
	$(INSTALL) -D -m 0644 $(PERFETTO_PKGDIR)/PerfettoConfig.cmake \
		$(STAGING_DIR)/usr/lib/cmake/Perfetto/PerfettoConfig.cmake
endef
endif

ifeq ($(BR2_PACKAGE_PERFETTO_TOOLS),y)

# The host compiler builds executables used for code generation. All target
# binaries and their dependencies use the RK3566 Buildroot cross-toolchain.
PERFETTO_GN_TARGET_ARGS = $(PERFETTO_GN_HOST_ARGS) \
	target_os="linux" \
	target_cpu="arm64" \
	target_triplet="$(GNU_TARGET_NAME)" \
	target_cc="$(TARGET_CC)" \
	target_cxx="$(TARGET_CXX)" \
	target_ar="$(TARGET_AR)" \
	target_strip="$(TARGET_STRIP)" \
	target_linker="" \
	target_sysroot="$(STAGING_DIR)" \
	extra_target_cflags="$(TARGET_CFLAGS)" \
	extra_target_cxxflags="$(TARGET_CXXFLAGS)" \
	extra_target_ldflags="$(TARGET_LDFLAGS)" \
	monolithic_binaries=true \
	enable_perfetto_tools=false \
	enable_perfetto_protovm_compiler=false \
	enable_perfetto_unittests=false \
	enable_perfetto_integration_tests=false \
	enable_perfetto_benchmarks=false

define PERFETTO_BUILD_TOOLS
	cd $(@D) && python3 tools/gn gen out/buildroot --args='$(PERFETTO_GN_TARGET_ARGS)'
	cd $(@D) && python3 tools/ninja -C out/buildroot -j$(PARALLEL_JOBS) \
		perfetto traced traced_probes
endef

define PERFETTO_INSTALL_TOOLS
	$(INSTALL) -D -m 0755 $(@D)/out/buildroot/perfetto $(TARGET_DIR)/usr/bin/perfetto
	$(INSTALL) -D -m 0755 $(@D)/out/buildroot/traced $(TARGET_DIR)/usr/bin/traced
	$(INSTALL) -D -m 0755 $(@D)/out/buildroot/traced_probes $(TARGET_DIR)/usr/bin/traced_probes
endef
endif

define PERFETTO_INSTALL_TARGET_CMDS
	$(call PERFETTO_INSTALL_SHARED,$(TARGET_DIR))
	$(PERFETTO_INSTALL_TOOLS)
endef

define PERFETTO_BUILD_CMDS
	$(PERFETTO_BUILD_SDK)
	$(PERFETTO_BUILD_TOOLS)
endef

$(eval $(generic-package))
