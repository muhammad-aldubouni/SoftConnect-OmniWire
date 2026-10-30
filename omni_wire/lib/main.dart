import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';
import 'package:omni_wire/core/app.dart';

typedef _SetEnvC = Int32 Function(Pointer<Utf8> name, Pointer<Utf8> value, Int32 overwrite);
typedef _SetEnvDart = int Function(Pointer<Utf8> name, Pointer<Utf8> value, int overwrite);

void _setLinuxEnvironmentVariables() {
  if (!Platform.isLinux) return;
  try {
    final libc = DynamicLibrary.process();
    final setenv = libc.lookupFunction<_SetEnvC, _SetEnvDart>('setenv');

    void safeSet(String key, String value) {
      final k = key.toNativeUtf8();
      final v = value.toNativeUtf8();
      try {
        setenv(k, v, 1);
      } finally {
        calloc.free(k);
        calloc.free(v);
      }
    }

    safeSet('WEBKIT_DISABLE_COMPOSITING_MODE', '1');
    safeSet('WEBKIT_DMABUF_RENDERER_FORCE_SHM', '1');
  } catch (_) {
    // Fallback or ignore if symbols cannot be resolved
  }
}

void main() {
  _setLinuxEnvironmentVariables();
  startApp();
}
