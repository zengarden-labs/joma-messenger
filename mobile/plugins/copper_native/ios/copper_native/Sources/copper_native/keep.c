// The bridge's entry points, which Dart looks up in the app at run time
// (flutter_rust_bridge's ExternalLibrary.process). Nothing in the app calls them, so
// without these references the linker would leave libcopper_mobile.a's objects out.
#include "copper_native.h"

#define KEEP(f) extern void f(void);
#define LIST(X) \
    X(frb_create_shutdown_callback) X(frb_dart_fn_deliver_output) \
    X(frb_dart_opaque_dart2rust_encode) X(frb_dart_opaque_drop_thread_box_persistent_handle) \
    X(frb_dart_opaque_rust2dart_decode) X(frb_free_wire_sync_rust2dart_dco) \
    X(frb_free_wire_sync_rust2dart_sse) X(frb_get_rust_content_hash) \
    X(frb_init_frb_dart_api_dl) X(frb_pde_ffi_dispatcher_primary) \
    X(frb_pde_ffi_dispatcher_sync) X(frb_rust_vec_u8_free) X(frb_rust_vec_u8_new) \
    X(frb_rust_vec_u8_resize) X(store_dart_post_cobject)
LIST(KEEP)
#define REF(f) (void *)f,
__attribute__((used)) void *const copper_native_keep[] = {LIST(REF)};
