#!/bin/bash
# Runs inside webos-pdk:linaro-4.9.4. Cross-builds zlib + OpenSSH (no OpenSSL) and assembles the ipk.
set -euo pipefail
source /w/versions.sh
export CC=arm-linux-gnueabi-gcc AR=arm-linux-gnueabi-ar RANLIB=arm-linux-gnueabi-ranlib STRIP=arm-linux-gnueabi-strip
B=/w/build; P=$B/prefix; mkdir -p $P

# zlib, static
if [ ! -f $P/lib/libz.a ]; then
  rm -rf $B/zlib && mkdir $B/zlib && tar --extract --gzip --file $B/src/zlib-$ZLIB_VERSION.tar.gz --directory $B/zlib --strip-components=1
  (cd $B/zlib && CHOST=arm-linux-gnueabi ./configure --static --prefix=$P >/dev/null && make -j8 >/dev/null && make install >/dev/null)
fi

# OpenSSH (set REBUILD=1 to force a fresh build)
S=$B/openssh
if [ -n "${REBUILD:-}" ] || [ ! -x $S/sshd ]; then
rm -rf $S && mkdir $S
tar --extract --gzip --file $B/src/openssh-$OPENSSH_VERSION.tar.gz --directory $S --strip-components=1
cd $S
# The device has glibc 2.8: clock_gettime is only in librt there (libc got it in 2.17).
export ac_cv_search_clock_gettime=-lrt LIBS=-lrt
# Kernel 2.6.35 has no seccomp filter, so use the rlimit sandbox. Linux poll() fails with EINVAL
# when nfds exceeds RLIMIT_NOFILE, so leave the fd limit out of it.
export CPPFLAGS=-DSANDBOX_SKIP_RLIMIT_NOFILE
# Cross-compiling makes configure assume select() breaks under rlimit; it doesn't on Linux.
sed -i 's/select_works_with_rlimit=no/select_works_with_rlimit=yes/' configure
./configure --host=arm-linux-gnueabi --prefix=/opt --sysconfdir=/opt/etc/openssh \
  --without-openssl --with-zlib=$P --with-sandbox=rlimit --without-pie --disable-strip \
  --with-privsep-path=/var/empty --with-privsep-user=nobody \
  --with-default-path=/usr/bin:/bin:/usr/sbin:/sbin:/opt/bin:/opt/sbin \
  > configure.log 2>&1 || { tail -20 configure.log; exit 1; }
# _FORTIFY_SOURCE pulls in __*_chk symbols newer than glibc 2.8.
find . -name Makefile -exec sed -i 's/-D_FORTIFY_SOURCE=2//g' {} +
make -j8 > make.log 2>&1 || { grep -E 'error|undefined reference' make.log | head; exit 1; }
fi
cd $S

# Stage the package
R=$B/pkgroot; A=$R/usr/palm/applications/$APPID; rm -rf $R; mkdir -p $A/opt/{bin,sbin,libexec,etc/openssh}
for f in ssh scp sftp ssh-add ssh-agent ssh-keygen ssh-keyscan; do $STRIP -o $A/opt/bin/$f $f; done
$STRIP -o $A/opt/sbin/sshd sshd
for f in sshd-session sshd-auth sftp-server ssh-pkcs11-helper ssh-sk-helper; do $STRIP -o $A/opt/libexec/$f $f; done
cp /w/package/files/sshd_config $A/opt/etc/openssh/sshd_config
# OpenSSH's licence must ship with the binaries; zlib's licence is in its README
cp $S/LICENCE $A/LICENCE.openssh
sed -n '/^Copyright notice/,$p' $B/zlib/README > $A/LICENCE.zlib
install -m 755 /w/package/files/sshd-session-wrapper $A/opt/libexec/sshd-session-wrapper
mkdir -p $A/upstart && cp /w/package/files/upstart $A/upstart/$APPID
# Refuse anything that needs a newer glibc than the device's 2.8
bad=$(for f in $A/opt/*/*; do arm-linux-gnueabi-objdump -T $f 2>/dev/null | grep -oE 'GLIBC_2\.(9|[1-9][0-9])' || true; done | sort -u)
[ -z "$bad" ] || { echo "binaries need newer glibc: $bad"; exit 1; }

# ipk = ar(debian-binary, control.tar.gz, data.tar.gz)
C=$B/control; rm -rf $C; mkdir -p $C
sed -e "s/@VERSION@/$PKG_VERSION/" -e "s/@APPID@/$APPID/" -e "s/@SIZE@/$(du -sk $R | cut -f1)/" /w/package/control/control > $C/control
cp /w/package/control/postinst /w/package/control/prerm $C/ && chmod 755 $C/postinst $C/prerm
O=$B/ipk; rm -rf $O; mkdir -p $O; echo 2.0 > $O/debian-binary
tar --create --gzip --owner=0 --group=0 --numeric-owner --file $O/control.tar.gz --directory $C .
tar --create --gzip --owner=0 --group=0 --numeric-owner --file $O/data.tar.gz --directory $R .
IPK=${APPID}_${PKG_VERSION}_armv7.ipk
rm -f /w/dist/*.ipk; python3 /w/scripts/mkar.py /w/dist/$IPK $O/debian-binary $O/control.tar.gz $O/data.tar.gz

# Feed index
cd /w/dist
{ cat $C/control
  echo "Filename: $IPK"
  echo "Size: $(stat --format=%s $IPK)"
  echo "MD5Sum: $(md5sum $IPK | cut -d' ' -f1)"
  echo; } > Packages
gzip --stdout --best Packages > Packages.gz
echo "Built dist/$IPK"; ls -la /w/dist
