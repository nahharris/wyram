use super::*;

#[test]
fn a_view_keeps_the_resource_live_until_the_last_handle_is_released() {
    let watch = Watch::new(None);
    let buffer = watch.allocate(Sort::Buffer, Some("Terrain"), 400);
    let view = buffer.clone();
    watch.lock().upload(&buffer, 300);
    let first = watch.lock().take(AllocatorReport::default());
    assert_eq!(first.resources.change.created_bytes, 400);
    assert_eq!(first.resources.change.uploaded_bytes, 300);
    drop(buffer);
    let retained = watch.lock().take(AllocatorReport::default());
    assert_eq!(retained.resources.live_bytes, 400);
    assert_eq!(retained.resources.change, Count::default());
    drop(view);
    let freed = watch.lock().take(AllocatorReport::default());
    assert_eq!(freed.resources.change.released_bytes, 400);
    assert_eq!(freed.resources.live_bytes, 0);
    assert_eq!(freed.resources.os_residency, "unsupported");
    assert_eq!(
        freed.resources.total.created,
        freed.resources.total.released
    );
}

#[test]
fn opaque_library_draws_and_missing_gpu_times_stay_unknown() {
    let watch = Watch::new(None);
    let (mut notes, _) = watch.begin_pass(&mut watch.lock(), Some(INTERFACE));
    notes.unseen(5);
    drop(notes);
    watch.lock().upload_untracked("interface", 1, 1024);
    let frame = watch.lock().take(AllocatorReport::default());
    assert_eq!(frame.frame_id, 1);
    assert_eq!(frame.timing, Timing::Unsupported);
    assert!(frame.passes[0].drawn.is_none());
    assert_eq!(frame.passes[0].primitives, Some(5));
    assert_eq!(frame.resources.kinds[0].uploaded_bytes, 1024);
    assert_eq!(frame.resources.kinds[0].live_bytes, None);
    assert_eq!(watch.lock().take(AllocatorReport::default()).frame_id, 2);
}
