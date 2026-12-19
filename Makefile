# Handwritten Makefile for the hyrax dependencies. Each dependency must be
# configured, compiled and installed. Some support testing. Some do
# not support parallel builds, with 'install' being particularly
# problematic. 
#
# This Makefile assumes that the environment variable 'prefix' has
# been set and that the directory $prefix/deps is the destination for
# these packages.
#
# Note that you can pass in extra flags for the configure scripts 
# using CONFIGURE_FLAGS=... and CMAKE_FLAGS opts on the command line.

# How to update this version number: 
# - The Major version number is incremented when 
# there is a huge architectural change - like we stop building a bunch of 
# dependencies and switch to public distributions for the packages. 
# - The minor version is incremented for package versions and maybe removing 
# one package and using a distro. 
# - The patch number is incremented when no package version is changed 
# but there are changes to how the packages are built.
#
# Major.Minor.Patch

VERSION = 1.68.1

# Uncomment this to include a site-specific set of Makefile lines
# include site.mk

# The names of the source code distribution files and and the dirs
# they unpack to.

aws_cdk=aws_sdk_cpp
aws_cdk_tag=1.11.665
# There is no dist - we pull this from github using a tag

bison=bison-3.3
bison_dist=$(bison).tar.xz

jpeg=jpeg-6b
jpeg_dist=jpegsrc.v6b.tar.gz

# openjpeg version bumped up for gdal 3.9.x jhrg 10/24/25
# openjpeg=openjpeg-2.4.0
openjpeg=openjpeg-2.5.3
openjpeg_dist=$(openjpeg).tar.gz

# Needed by GDAL, build and installed in a special directory under
# $prefix and use it only with GDAL. jhrg 10/30/20
# proj=proj-9.7.0 - requires C++-17. jhrg 9/19/25
proj=proj-9.5.1
proj_dist=$(proj).tar.gz

# This version of GDAL buildsi using autotools. jhrg 9/3/26
# gdal=gdal-3.2.1

# This (3.9.3) is the last version of gdal that does not require c++-17. jhrg 9/17/25
gdal=gdal-3.9.3

# GDAL dropped autoconf/automake in favor of CMake starting around 3.5, so
# gdal-configure-stamp (below) now drives cmake instead of ./configure. jhrg 9/2/26
# NOT YET - with Rocky 9 we get a default compiler with C++17 support, which 
# gdal > 3.9 requires. jhrg 9/3/26
# gdal=gdal-3.13.3
gdal_dist=$(gdal).tar.gz

gridfields=gridfields-1.0.5
gridfields_dist=$(gridfields).tar.gz

# hdf4=hdf-4.2.16 retired - 5/8/24 ndap
hdf4=hdf4-hdf4.3.0.e
hdf4_dist=$(hdf4).tar.gz

hdfeos=hdfeos
hdfeos_dist=HDF-EOS2.19v1.00.tar.Z
# This version of HDF-EOS for HDF4 is broken. jhrg 5/7/23
# hdfeos_dist=HDF-EOS2.20v1.00.tar.Z

hdf5=hdf5-2.1.1
hdf5_dist=$(hdf5).tar.gz

netcdf4=netcdf-493-e
netcdf4_dist=$(netcdf4).tar.gz

stare=STARE-1.1.0
stare_dist=$(stare).tar.bz2

# Packages that are built. jhrg 10/10/25

# I think only OSX needs the icu dependency. jhrg 10/29/20
# I Removed the icu dependency because it is not needed for OSX anymore. jhrg 10/11/24
# Removed sqlite3 since it's part of OSX and Linux. jhrg 10/20/25
.PHONY: $(deps)
deps = bison jpeg openjpeg gridfields hdf4 \
hdfeos hdf5 netcdf4 proj gdal stare aws_cdk $(extra_targets) list-built list-not-built

# Removed lots of stuff because for Docker builds, we can use any decent
# yum/rpm repo (e.g. EPEL). jhrg 8/18/21
#
# But... We use a special version of netCDF4 that includes calls to use/enable
# Direct I/O _writes_. While the public HDF5 library makes these available, the
# netCDF4 library does not. So, we added public calls for Direct I/O writes.
# jhrg 1/5/24
.PHONY: $(docker_deps)
docker_deps = gridfields stare hdf4 hdfeos netcdf4 aws_cdk $(extra_targets) list-built list-not-built

# NB The environment variable $prefix is assumed to be set.
src = src
defaults = --disable-dependency-tracking --enable-silent-rules

# On newer Xcode toolchains, CMake defaults to the host macOS point release.
# If MACOSX_DEPLOYMENT_TARGET is supplied on Darwin, pass it through so the
# CMake-built dependencies can match BES/libdap. Leave Linux and unset cases alone.
#
# GDAL_OSX_FLAGS: on macOS, GDAL's optional-library detection links whatever it
# finds - Homebrew bottles via Homebrew's pkg-config (json-c, openssl, zstd,
# webp, libgeotiff -> a second libproj, ...) and Anaconda libraries via
# CONDA_PREFIX/CMake config files (expat). That makes the installed libgdal
# depend on /opt/homebrew or anaconda, so the tarball won't work on another Mac.
# CMAKE_IGNORE_PREFIX_PATH alone doesn't stop this (pkg-config reports
# /opt/homebrew/opt/... and Cellar paths, not /opt/homebrew itself), so turn
# off all external libraries and allow only ours (PROJ, jpeg, openjpeg) plus
# libraries from the macOS SDK. GDAL uses its bundled copies of json-c, png,
# tiff and geotiff. Any GDAL_USE_X=ON that isn't found fails configure.
CMAKE_OSX_FLAGS =
GDAL_OSX_FLAGS =
ifeq ($(shell uname -s),Darwin)
GDAL_OSX_FLAGS = "-DCMAKE_IGNORE_PREFIX_PATH=/opt/homebrew;/usr/local" \
	-DGDAL_USE_EXTERNAL_LIBS=OFF \
	-DGDAL_USE_JPEG=ON \
	-DGDAL_USE_ZLIB=ON \
	-DGDAL_USE_CURL=ON \
	-DGDAL_USE_ICONV=ON \
	-DGDAL_USE_LIBXML2=ON
ifneq ($(strip $(MACOSX_DEPLOYMENT_TARGET)),)
CMAKE_OSX_FLAGS = -DCMAKE_OSX_DEPLOYMENT_TARGET=$(MACOSX_DEPLOYMENT_TARGET)
endif
endif

# Number of parallel jobs for 'cmake --build'. A bare '--parallel' means an
# unlimited 'make -j' with the Makefile generator, which can exhaust memory on
# small CI runners. Override with 'make NPROC=n ...'.
NPROC ?= $(shell getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)
deps_clean = $(deps:%=%-clean)
deps_really_clean = $(deps:%=%-really-clean)

.PHONY: for-travis
for-travis: prefix-set
	for d in $(deps); do $(MAKE) $(MFLAGS) $$d; done

.PHONY: for-docker
for-docker: prefix-set
	for d in $(docker_deps); do $(MAKE) $(MFLAGS) $$d; done

clean: $(deps_clean)

.PHONY: really-clean
really-clean: $(deps_really_clean)

.PHONY: uninstall
uninstall: prefix-set
	-rm -rf $(prefix)/deps/*

.PHONY: dist
dist: really-clean
	(cd ../ && tar --create --file hyrax-dependencies-$(VERSION).tar \
	 --exclude='.*' --exclude='*~'  --exclude=extra_downloads \
	 --exclude=scripts --exclude=OSX_Resources hyrax-dependencies)

.PHONY: install
install:
	@echo "Nothing to do for install in hyrax-dependencies"

.PHONY: check
check:
	@echo "Nothing to do for check in hyrax-dependencies"

# These targets are 'support' targets for the main targets above. jhrg 10/10/25
.PHONY: prefix-set
prefix-set: rhel
	@if test -z "$$prefix"; then \
	echo "The env variable 'prefix' must be set. See README"; exit 1; fi

# Look for RHEL 8 or 9
.PHONY: rhel
rhel:
	@if test -f /etc/redhat-release; then \
	    if grep -q -e'[89]\.' /etc/redhat-release && echo $$CPPFLAGS | grep -q tirpc; then \
	        echo "RHEL found, and CPPFLAGS is set"; \
	    else \
	        echo "RHEL not found and/or CPPFLAGS not set; source spath.sh"; \
	        exit 1; \
            fi; \
	fi

.PHONY: list-built
list-built:
	@echo
	@echo "*** Packages built and installed ***"
	@ls -1 *-install-stamp
	@echo "*** ---------------------------- ***"

# These two rules are here to suppress errors about these automatically-generated
# rules not existing. jhrg 1/27/21
.PHONY: list-built-clean
list-built-clean:

.PHONY: list-built-really-clean
list-built-really-clean:

# list-built is nice, but what was not built!
# I added '|| true' because the grep command return false 
# with no output. jhrg 4/27/26
.PHONY: list-not-built
list-not-built:
	@echo "*** Missing dependencies ***"
	@./dependencies-not-built.sh || true
	@echo "*** ---------------------------- ***"


.PHONY: list-not-built-clean
list-not-built-clean:

.PHONY: list-not-built-really-clean
list-not-built-really-clean:


# AWS C++ SDK
aws_cdk_src=$(src)/$(aws_cdk)-$(aws_cdk_tag)
aws_cdk_prefix=$(prefix)/deps

$(aws_cdk_src)-stamp:
	@if test -d $(aws_cdk_src); then \
	    echo "Using existing AWS SDK git clone"; \
	else \
	    git clone --depth 1 --shallow-submodules --branch $(aws_cdk_tag) --recurse-submodules https://github.com/aws/aws-sdk-cpp $(aws_cdk_src); \
	fi
	echo timestamp > $(aws_cdk_src)-stamp

aws_cdk-configure-stamp:  $(aws_cdk_src)-stamp
	mkdir -p $(aws_cdk_src)/build
	(cd $(aws_cdk_src)/build \
	 && cmake .. -DCMAKE_BUILD_TYPE=Debug -DCMAKE_INSTALL_PREFIX=$(prefix)/deps -DBUILD_ONLY="s3" \
	 	$(CMAKE_OSX_FLAGS) -DAUTORUN_UNIT_TESTS=OFF $(CMAKE_FLAGS))
	echo timestamp > aws_cdk-configure-stamp

# We might want to use for development cmake --build . "--config Debug"
aws_cdk-compile-stamp: aws_cdk-configure-stamp
	(cd $(aws_cdk_src)/build && cmake --build . --config Debug --parallel $(NPROC))
	echo timestamp > aws_cdk-compile-stamp

# As above, cmake --install . "--config Debug"
aws_cdk-install-stamp: aws_cdk-compile-stamp
	(cd $(aws_cdk_src)/build && cmake --install . --config Debug)
	echo timestamp > aws_cdk-install-stamp

aws_cdk-clean:
	-rm aws_cdk-*-stamp
	-(cd  $(aws_cdk_src)/build && cmake --build . --target clean)

aws_cdk-really-clean: aws_cdk-clean
	-rm $(src)/$(aws_cdk)-*-stamp
	-rm -rf $(aws_cdk_src)/build

.PHONY: aws_cdk
aws_cdk: aws_cdk-install-stamp

# JPEG
jpeg_src=$(src)/$(jpeg)
jpeg_prefix=$(prefix)/deps

# Why use a 'stamp' file here instead of the directory itself? The
# directory's modification time is updated by the compile target, which
# means that the configure and compilation will be repeated until the
# compilation makes no change in the directory. The -stamp file will
# not be modified by the compile target
$(jpeg_src)-stamp:
	tar -xzf downloads/$(jpeg_dist) -C $(src)
	echo timestamp > $(jpeg_src)-stamp

jpeg-configure-stamp:  $(jpeg_src)-stamp
	(cd $(jpeg_src) && ./configure $(CONFIGURE_FLAGS) $(defaults) --prefix=$(jpeg_prefix) CFLAGS="-O2 -fPIC -Wno-implicit-int")
	echo timestamp > jpeg-configure-stamp

jpeg-compile-stamp: jpeg-configure-stamp
	(cd $(jpeg_src) && $(MAKE) $(MFLAGS))
	echo timestamp > jpeg-compile-stamp

jpeg-install-stamp: jpeg-compile-stamp
	mkdir -p $(jpeg_prefix)/bin
	mkdir -p $(jpeg_prefix)/man/man1
	mkdir -p $(jpeg_prefix)/lib
	mkdir -p $(jpeg_prefix)/include
	(cd $(jpeg_src) && $(MAKE) $(MFLAGS) -j1 install \
	&& cp libjpeg.a $(jpeg_prefix)/lib \
	&&  cp *.h $(jpeg_prefix)/include)
	echo timestamp > jpeg-install-stamp

jpeg-clean:
	-rm jpeg-*-stamp
	-(cd  $(jpeg_src) && $(MAKE) $(MFLAGS) clean)


jpeg-really-clean: jpeg-clean
	-rm $(src)/jpeg-*-stamp
	-rm -rf $(jpeg_src)

.PHONY: jpeg
jpeg: jpeg-install-stamp

# Bison 3 (Needed by libdap)
bison_src=$(src)/$(bison)
bison_prefix=$(prefix)/deps

$(bison_src)-stamp:
	tar -xf downloads/$(bison_dist) -C $(src)
	echo timestamp > $(bison_src)-stamp

bison-configure-stamp:  $(bison_src)-stamp
	(cd $(bison_src) && ./configure $(defaults) --prefix=$(bison_prefix))
	echo timestamp > bison-configure-stamp

bison-compile-stamp: bison-configure-stamp
	(cd $(bison_src) && $(MAKE) $(MFLAGS) CFLAGS=-Wno-incompatible-function-pointer-types)
	echo timestamp > bison-compile-stamp

bison-install-stamp: bison-compile-stamp
	(cd $(bison_src) && $(MAKE) $(MFLAGS) install)
	echo timestamp > bison-install-stamp

bison-clean:
	-rm bison-*-stamp
	-(cd  $(bison_src) && $(MAKE) $(MFLAGS) clean)

bison-really-clean: bison-clean
	-rm $(src)/bison-*-stamp	
	-rm -rf $(bison_src)

.PHONY: bison
bison: bison-install-stamp

# OpenJPEG
openjpeg_src=$(src)/$(openjpeg)
openjpeg_prefix=$(prefix)/deps

$(openjpeg_src)-stamp:
	tar -xzf downloads/$(openjpeg_dist) -C $(src)
	echo timestamp > $(openjpeg_src)-stamp

openjpeg-configure-stamp:  $(openjpeg_src)-stamp
	mkdir -p $(openjpeg_src)/build
	(cd $(openjpeg_src)/build \
	 && cmake -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX:PATH=$(prefix)/deps \
	 -DCMAKE_C_FLAGS="-fPIC -O2" $(CMAKE_OSX_FLAGS) $(CMAKE_FLAGS) ..)
	echo timestamp > openjpeg-configure-stamp

openjpeg-compile-stamp: openjpeg-configure-stamp
	(cd $(openjpeg_src)/build && $(MAKE) $(MFLAGS))
	echo timestamp > openjpeg-compile-stamp

openjpeg-install-stamp: openjpeg-compile-stamp
	(cd $(openjpeg_src)/build && $(MAKE) $(MFLAGS) -j1 install)
	echo timestamp > openjpeg-install-stamp

openjpeg-clean:
	-rm openjpeg-*-stamp
	-(cd  $(openjpeg_src)/build && $(MAKE) $(MFLAGS) clean)

openjpeg-really-clean: openjpeg-clean
	-rm $(src)/openjpeg-*-stamp	
	-rm -rf $(openjpeg_src)/build

.PHONY: openjpeg
openjpeg: openjpeg-install-stamp

gdal_src=$(src)/$(gdal)
gdal_prefix=$(prefix)/deps

# GDAL 3.9.3 bundles libpng 1.6.37, whose pngpriv.h includes the classic Mac OS
# header <fp.h> when TARGET_OS_MAC is defined. Newer macOS SDKs define
# TARGET_OS_MAC via <stdlib.h>, so the bundled libpng fails to build with
# "'fp.h' file not found". Drop that test; macOS has <math.h>. (Newer libpng
# removed the <fp.h> include.) This is a no-op on Linux.
$(gdal_src)-stamp:
	tar -xzf downloads/$(gdal_dist) -C $(src)
	sed -i.orig 's/defined(__SC__) || defined(TARGET_OS_MAC)/defined(__SC__)/' \
		$(gdal_src)/frmts/png/libpng/pngpriv.h
	echo timestamp > $(gdal_src)-stamp

#	if ! test -d "$$proj_libdir"; then proj_libdir="$(proj_prefix)/lib"; export LDFLAGS="$$LDFLAGS -lproj"; fi ; \
#	export LDFLAGS="$$LDFLAGS -lpthread -lm -L$$proj_libdir"; \

# GDAL >= ~3.5 configures/builds with CMake instead of autoconf/automake. The
# CMake option names below were chosen to reproduce, as closely as possible,
# the effect of the old ./configure flags used for gdal-3.2.1:
#
#   --prefix=...                -> -DCMAKE_INSTALL_PREFIX=...
#   --with-pic                  -> implied: CMake's GDAL_OBJECT_LIBRARIES_POSITION_INDEPENDENT_CODE
#                                   defaults to the value of BUILD_SHARED_LIBS (ON by default)
#   --with-openjpeg             -> -DGDAL_USE_OPENJPEG=ON
#   --without-jasper            -> n/a: the JasPer JPEG2000 driver was removed from GDAL's
#                                   CMake build entirely; OpenJPEG is the only JPEG2000 backend now
#   --disable-all-optional-drivers -> -DGDAL_BUILD_OPTIONAL_DRIVERS=OFF -DOGR_BUILD_OPTIONAL_DRIVERS=OFF
#   --enable-driver-grib        -> -DGDAL_ENABLE_DRIVER_GRIB=ON
#   --with-proj=...             -> -DCMAKE_PREFIX_PATH="...;..." so find_package(PROJ) locates it
#                                   (there's no more autotools-style link test to work around, so
#                                   --with-proj-extra-lib-for-test and debug-proj-pkg-config.sh are gone)
#   --without-python            -> -DBUILD_PYTHON_BINDINGS=OFF
#   --without-netcdf            -> -DGDAL_USE_NETCDF=OFF
#   --without-hdf5              -> -DGDAL_USE_HDF5=OFF
#   --without-hdf4              -> -DGDAL_USE_HDF4=OFF
#   --without-sqlite3           -> -DGDAL_USE_SQLITE3=OFF
#   --without-pg                -> -DGDAL_USE_POSTGRESQL=OFF
#   --without-cfitsio           -> -DGDAL_USE_CFITSIO=OFF
#
# Also added -DBUILD_TESTING=OFF: CMake's GDAL defaults BUILD_TESTING to ON,
# which autotools' GDAL never did for this build (and pulls in autotest/perftest
# tooling we don't want here).
#
# jpeg-include shim: $(jpeg_prefix)/include (== $(prefix)/deps/include) is a
# shared dumping ground for many packages' headers, and hdfeos's
# --enable-install-include (see hdfeos-configure-stamp) copies its own private
# gctp/include/proj.h in there too. CMake's find_package(JPEG) resolves
# jpeglib.h to that same shared directory, which then puts hdfeos's bogus
# proj.h ahead of the real one (from $(proj_prefix)/include) on GDAL's include
# path and breaks the build with errors like "unknown type name 'PJ_CONTEXT'".
# autotools' GDAL never hit this because it was never told to look in
# $(prefix)/deps/include for jpeg.h in the first place. Sidestep it by giving
# CMake a private directory that only symlinks the jpeg-6b headers (all named
# j*.h, so this can't accidentally pick up hdfeos's proj.h/cproj.h).
#
# TIFF/GeoTIFF: use GDAL's internal copies so GDAL never links an external
# libgeotiff (which brings its own libproj) alongside $(proj_prefix)'s libproj.
#
# The old 'export CPPFLAGS=... -I/opt/homebrew/include' line was removed: CMake
# ignores CPPFLAGS (it reads only CFLAGS/CXXFLAGS/LDFLAGS), so it had no effect.
# PROJ's headers are found via CMAKE_PREFIX_PATH.
#
# The proj/jpeg/openjpeg prerequisites make 'make gdal' work on a clean tree.
gdal-configure-stamp: $(gdal_src)-stamp proj-install-stamp jpeg-install-stamp openjpeg-install-stamp
	mkdir -p $(CURDIR)/$(gdal_src)/build/jpeg-include
	ln -sf $(jpeg_prefix)/include/j*.h $(CURDIR)/$(gdal_src)/build/jpeg-include/
	(cd $(gdal_src) && \
	export LDFLAGS="$$LDFLAGS -L$$prefix/deps/lib -Wl,-rpath -Wl,$$prefix/deps/lib \
	    -L$$prefix/deps/proj/lib -Wl,-rpath -Wl,$$prefix/deps/proj/lib -lpthread -lm "; \
	export proj_libdir="$(proj_prefix)/lib"; \
	export deps_libdir="$(prefix)/deps/lib"; \
	if test -d "$(proj_prefix)/lib64"; then \
		export proj_libdir="$$proj_libdir $(proj_prefix)/lib64"; \
	fi; \
	if test -d "$(prefix)/deps/lib64"; then \
		export deps_libdir="$$deps_libdir $(prefix)/deps/lib64"; \
	fi; \
	if [[ "$$OSTYPE" == "darwin"* ]]; then \
		export PKG_CONFIG_PATH=$(prefix)/deps/lib/pkgconfig; \
	else \
		for dir in $$proj_libdir $$deps_libdir; do \
			if test -d "$$dir"; then \
				export LDFLAGS="$$LDFLAGS -L$$dir -Wl,-rpath -Wl,$$dir"; \
			fi; \
			if test -d "$$dir/pkgconfig"; then \
				if test -n "$$PKG_CONFIG_PATH"; then \
					export PKG_CONFIG_PATH="$$PKG_CONFIG_PATH:$$dir/pkgconfig"; \
				else \
					export PKG_CONFIG_PATH="$$dir/pkgconfig"; \
				fi; \
			fi; \
		done; \
		export LDFLAGS="$$LDFLAGS -lproj"; \
	fi; \
	cmake -S . -B build \
	  -DCMAKE_BUILD_TYPE=Release \
	  -DCMAKE_INSTALL_PREFIX=$(gdal_prefix) \
	  -DCMAKE_PREFIX_PATH="$(proj_prefix);$(prefix)/deps" \
	  -DCMAKE_INSTALL_RPATH="$(prefix)/deps/lib;$(proj_prefix)/lib" \
	  -DCMAKE_INSTALL_RPATH_USE_LINK_PATH=ON \
	  -DJPEG_INCLUDE_DIR=$(CURDIR)/$(gdal_src)/build/jpeg-include \
	  $(CMAKE_OSX_FLAGS) \
	  $(GDAL_OSX_FLAGS) \
	  -DBUILD_TESTING=OFF \
	  -DBUILD_PYTHON_BINDINGS=OFF \
	  -DGDAL_USE_OPENJPEG=ON \
	  -DGDAL_USE_TIFF_INTERNAL=ON \
	  -DGDAL_USE_GEOTIFF_INTERNAL=ON \
	  -DGDAL_BUILD_OPTIONAL_DRIVERS=OFF \
	  -DOGR_BUILD_OPTIONAL_DRIVERS=OFF \
	  -DGDAL_ENABLE_DRIVER_GRIB=ON \
	  -DGDAL_USE_NETCDF=OFF \
	  -DGDAL_USE_HDF5=OFF \
	  -DGDAL_USE_HDF4=OFF \
	  -DGDAL_USE_SQLITE3=OFF \
	  -DGDAL_USE_POSTGRESQL=OFF \
	  -DGDAL_USE_CFITSIO=OFF \
	  $(CMAKE_FLAGS); \
	)
	echo timestamp > gdal-configure-stamp

gdal-compile-stamp: gdal-configure-stamp
	(cd $(gdal_src) && cmake --build build --parallel $(NPROC))
	echo timestamp > gdal-compile-stamp

gdal-install-stamp: gdal-compile-stamp
	(cd $(gdal_src) && cmake --install build)
	echo timestamp > gdal-install-stamp

gdal-clean:
	-rm gdal-*-stamp
	-(cd  $(gdal_src) && cmake --build build --target clean)

gdal-really-clean: gdal-clean
	-rm $(gdal_src)-stamp
	-rm -rf $(gdal_src)/build
	-rm -rf $(gdal_src)

.PHONY: gdal
gdal: gdal-install-stamp

# proj6 Make a special directory for this since HDFEOS also installs
# a 'proj.h' header and the hdf4 handler needs to find it. In the
# future, invert this, making HDFEOS use the special install. The
# hdf4 handler will have to be modified to use a special set of
# dependencies. jhrg 10/29/20
# Moved to proj 9.x - jhrg 9/19/25
proj_src=$(src)/$(proj)
proj_prefix=$(prefix)/deps/proj

$(proj_src)-stamp:
	tar -xzf downloads/$(proj_dist) -C $(src)
	echo timestamp > $(proj_src)-stamp

proj-configure-stamp: $(proj_src)-stamp
	mkdir -p $(proj_src)/build
	(cd $(proj_src)/build \
	 && cmake -DCMAKE_INSTALL_PREFIX=$(proj_prefix) -DCMAKE_C_FLAGS="-fPIC -O2" $(CMAKE_OSX_FLAGS) $(CMAKE_FLAGS) \
        -DENABLE_TIFF:bool=OFF -DCMAKE_PREFIX_PATH=$(prefix)/deps ..)
	echo timestamp > proj-configure-stamp

proj-compile-stamp: proj-configure-stamp
	(cd $(proj_src)/build && $(MAKE) $(MFLAGS))
	echo timestamp > proj-compile-stamp

proj-install-stamp: proj-compile-stamp
	(cd $(proj_src)/build && $(MAKE) $(MFLAGS) -j1 install)
	pkg-config --list-all
	echo timestamp > proj-install-stamp

proj-clean:
	-rm proj-*-stamp
	-(cd  $(proj_src)/build && $(MAKE) $(MFLAGS) uninstall clean)

proj-really-clean: proj-clean
	-rm $(src)/proj-*-stamp
	-rm -rf $(proj_src)/build

.PHONY: proj
proj: proj-install-stamp

# Gridfields 
gridfields_src=$(src)/$(gridfields)
gridfields_prefix=$(prefix)/deps

$(gridfields_src)-stamp:
	tar -xzf downloads/$(gridfields_dist) -C $(src)
	echo timestamp > $(gridfields_src)-stamp

gridfields-configure-stamp:  $(gridfields_src)-stamp
	(cd $(gridfields_src) && ./configure $(CONFIGURE_FLAGS) $(defaults) --disable-netcdf \
	--prefix=$(gridfields_prefix) CXXFLAGS="-fPIC -O2")
	echo timestamp > gridfields-configure-stamp

gridfields-compile-stamp: gridfields-configure-stamp
	(cd $(gridfields_src) && $(MAKE) $(MFLAGS))
	echo timestamp > gridfields-compile-stamp

# Force -j1 for install
gridfields-install-stamp: gridfields-compile-stamp
	(cd $(gridfields_src) && $(MAKE) $(MFLAGS) -j1 install)
	echo timestamp > gridfields-install-stamp

gridfields-clean:
	-rm gridfields-*-stamp
	-(cd  $(gridfields_src) && $(MAKE) $(MFLAGS) clean)

gridfields-really-clean: gridfields-clean
	-rm $(gridfields_src)-stamp
	-rm -rf $(gridfields_src)

.PHONY: gridfields
gridfields: gridfields-install-stamp

# HDF4 
hdf4_src=$(src)/$(hdf4)
hdf4_prefix=$(prefix)/deps

$(hdf4_src)-stamp:
	tar -xzf downloads/$(hdf4_dist) -C $(src)
	echo timestamp > $(hdf4_src)-stamp

hdf4-configure-stamp:  $(hdf4_src)-stamp
	(cd $(hdf4_src) && ./configure $(CONFIGURE_FLAGS) $(defaults) CFLAGS=-w \
	--disable-fortran --enable-production --disable-netcdf \
	--with-pic --with-jpeg=$(jpeg_prefix) --enable-hdf4-xdr \
	--prefix=$(hdf4_prefix))
	echo timestamp > hdf4-configure-stamp

hdf4-compile-stamp: hdf4-configure-stamp
	(cd $(hdf4_src) && $(MAKE) $(MFLAGS))
	echo timestamp > hdf4-compile-stamp

# Force -j1 for install
# The copies of ncdump and ncgen installed by hdf4 are evil ;-)
# remove them to avoid in advertanly using them in tests (e.g.,
# fonc's tests). jhrg 4/10/15
hdf4-install-stamp: hdf4-compile-stamp
	(cd $(hdf4_src) && $(MAKE) $(MFLAGS) -j1 install)
	-rm $(hdf4_prefix)/bin/ncdump
	-rm $(hdf4_prefix)/bin/ncgen
	echo timestamp > hdf4-install-stamp

hdf4-clean:
	-rm hdf4-*-stamp
	-(cd  $(hdf4_src) && $(MAKE) $(MFLAGS) clean)

hdf4-really-clean: hdf4-clean
	-rm $(hdf4_src)-stamp
	-rm -rf $(hdf4_src)

.PHONY: hdf4
hdf4: 
	$(MAKE) $(MFLAGS) hdf4-install-stamp

# HDF EOS2 
hdfeos_src=$(src)/$(hdfeos)
hdfeos_prefix=$(prefix)/deps

$(hdfeos_src)-stamp:
	tar -xzf downloads/$(hdfeos_dist) -C $(src)
	echo timestamp > $(hdfeos_src)-stamp

# This block below was used for many years to build hdfeos. I have replaced it with
# the code we have now, but this is so fragile I'm keeping the old way here because
# someone may need it and not know about it (and thus not know to extract it from
# git). jhrg 10/0/25
#cd $(hdfeos_src) \
#		&& echo "Using h4cc from $(hdf4_prefix)/bin" \
#		&& CC=$(hdf4_prefix)/bin/h4cc \
#		   ./configure $(CONFIGURE_FLAGS) $(defaults) \
#			--disable-fortran --enable-production	\
#			--with-pic --enable-install-include \
#			--with-hdf4=$(hdf4_prefix) --prefix=$(hdfeos_prefix); \

# In the configure command, the path $(hdfeos_src)/gctp/include is forced
# to the front of CPPFLAGS so that it will take precedence over any other
# path that might be on CPPFLAGS (e.g., because something like homebrew/include
# is there) that contains the libproj header 'proj.h'. The hdfeos code has
# a header named 'proj.h' that it must find. jhrg 10/20/265
#
hdfeos-configure-stamp:  $(hdfeos_src)-stamp
	cd $(hdfeos_src) \
	&& echo "Using stock gcc/++" \
	&& CPPFLAGS="-I$(hdfeos_src)/gctp/include -I$(prefix)/deps/include $(CPPFLAGS)" \
	   LDFLAGS="-L$(prefix)/deps/lib $(LDFLAGS)" \
	   ./configure $(CONFIGURE_FLAGS) $(defaults) \
		--disable-fortran --enable-production	\
		--with-pic --enable-install-include \
		--prefix=$(hdfeos_prefix);
	echo timestamp > hdfeos-configure-stamp

hdfeos-compile-stamp: hdfeos-configure-stamp
	(cd $(hdfeos_src) && $(MAKE) $(MFLAGS) \
		CFLAGS="-Wno-implicit-int  -Wno-implicit-function-declaration")
	echo timestamp > hdfeos-compile-stamp

# Force -j1 for install
hdfeos-install-stamp: hdfeos-compile-stamp
	(cd $(hdfeos_src) && $(MAKE) $(MFLAGS) -j1 install)
	echo timestamp > hdfeos-install-stamp

hdfeos-clean:
	-rm hdfeos-*-stamp
	-(cd  $(hdfeos_src) && $(MAKE) $(MFLAGS) clean)

hdfeos-really-clean: hdfeos-clean
	-rm $(hdfeos_src)-stamp
	-rm -rf $(hdfeos_src)

.PHONY: hdfeos
hdfeos:
	$(MAKE) $(MFLAGS) hdfeos-install-stamp

# HDF5 use CMake starting from 2.0 
hdf5_src=$(src)/$(hdf5)
hdf5_prefix=$(prefix)/deps

$(hdf5_src)-stamp:
	tar -xzf downloads/$(hdf5_dist) -C $(src)
	echo timestamp > $(hdf5_src)-stamp

hdf5-configure-stamp:  $(hdf5_src)-stamp
	(cd $(hdf5_src) && cmake -S . -B build \
	  -DCMAKE_INSTALL_PREFIX=$(hdf5_prefix) \
	  $(CMAKE_OSX_FLAGS) \
	  -DBUILD_SHARED_LIBS=ON \
          -DHDF5_BUILD_HL_LIB=ON \
          -DHDF5_ENABLE_ZLIB_SUPPORT=ON \
          -DZLIB_USE_EXTERNAL=ON\
          -DZLIB_USE_LOCALCONTENT=OFF\
          -DZLIB_TGZ_NAME=zlib-1.3.1.tar.gz\
          -DHDF5_ALLOW_EXTERNAL_SUPPORT=TGZ\
          -DHDF5_ENABLE_SZIP_SUPPORT=OFF \
          -DHDF5_BUILD_CPP_LIB=OFF \
          -DHDF5_BUILD_FORTRAN=OFF \
          -DHDF5_BUILD_JAVA=OFF \
          -DHDF5_BUILD_EXAMPLES=OFF \
          -DBUILD_TESTING=OFF \
          -DHDF5_ENABLE_PARALLEL=OFF)
	echo timestamp > hdf5-configure-stamp

hdf5-compile-stamp: hdf5-configure-stamp
	(cd $(hdf5_src) && cmake --build build --parallel $(NPROC))
	echo timestamp > hdf5-compile-stamp

hdf5-install-stamp: hdf5-compile-stamp
	(cd $(hdf5_src)/build && cmake --install .)
	echo timestamp > hdf5-install-stamp

hdf5-clean:
	-rm hdf5-*-stamp
	-(cd  $(hdf5_src)/build && cmake --build . --target clean)

hdf5-really-clean: hdf5-clean
	-rm $(hdf5_src)-stamp
	-rm -rf $(hdf5_src)

.PHONY: hdf5
hdf5: hdf5-install-stamp

# netcdf4 
netcdf4_src=$(src)/$(netcdf4)
netcdf4_prefix=$(prefix)/deps

$(netcdf4_src)-stamp:
	tar -xzf downloads/$(netcdf4_dist) -C $(src)
	echo timestamp > $(netcdf4_src)-stamp

netcdf4-configure-stamp:  $(netcdf4_src)-stamp
	(cd $(netcdf4_src) && ./configure $(CONFIGURE_FLAGS) $(defaults) \
	--prefix=$(netcdf4_prefix) CPPFLAGS="$(CPPFLAGS) -I$(hdf5_prefix)/include" \
	CFLAGS="-fPIC -O2" LDFLAGS="$(LDFLAGS) -L$(hdf5_prefix)/lib -Wl,-rpath,$(hdf5_prefix)/lib")
	echo timestamp > netcdf4-configure-stamp

netcdf4-compile-stamp: netcdf4-configure-stamp
	(cd $(netcdf4_src) && $(MAKE) $(MFLAGS))
	echo timestamp > netcdf4-compile-stamp

# Force -j1 for install
netcdf4-install-stamp: netcdf4-compile-stamp
	(cd $(netcdf4_src) && $(MAKE) $(MFLAGS) -j1 install)
	echo timestamp > netcdf4-install-stamp

netcdf4-clean:
	-rm netcdf4-*-stamp
	-(cd  $(netcdf4_src) && $(MAKE) $(MFLAGS) clean)

netcdf4-really-clean: netcdf4-clean
	-rm $(netcdf4_src)-stamp
	-rm -rf $(netcdf4_src)

.PHONY: netcdf4
netcdf4: netcdf4-install-stamp

stare_src=src/$(stare)
stare_prefix=$(prefix)/deps

#STARE
$(src)/$(stare)-stamp:
	tar -xjf downloads/$(stare_dist) -C $(src)
	echo timestamp > $(src)/$(stare)-stamp

stare-configure-stamp: $(src)/$(stare)-stamp
	mkdir -p $(stare_src)/build
	(cd $(stare_src)/build && cmake .. \
		-DCMAKE_INSTALL_PREFIX:PATH=$(stare_prefix) \
		$(CMAKE_OSX_FLAGS) \
		-DCMAKE_POLICY_VERSION_MINIMUM=3.5) 
	echo timestamp > stare-configure-stamp

stare-compile-stamp: stare-configure-stamp
	(cd $(stare_src)/build && $(MAKE) $(MFLAGS))
	echo timestamp > stare-compile-stamp

stare-install-stamp: stare-compile-stamp
	(cd $(stare_src)/build && $(MAKE) $(MFLAGS) install)
	echo timestamp > stare-install-stamp

stare-clean:
	-rm stare-*-stamp
	-(cd  $(stare_src)/build && $(MAKE) $(MFLAGS) clean)

stare-really-clean: stare-clean
	-rm $(src)/$(stare)-stamp
	-rm -rf $(src)/$(stare)/build

.PHONY: stare
stare: stare-install-stamp
