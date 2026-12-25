use super::watch;

#[test]
#[ignore = "requires a real graphics adapter"]
fn texture_views_hold_their_allocation_and_buffer_uploads_are_counted() {
    let adapter =
        pollster::block_on(wgpu::Instance::default().request_adapter(&Default::default())).unwrap();
    let gpu = pollster::block_on(adapter.request_device(&Default::default())).unwrap();
    let (device, queue) = watch(gpu, true);
    let texture = device.create_texture(&wgpu::TextureDescriptor {
        label: Some("Test texture"),
        size: wgpu::Extent3d {
            width: 8,
            height: 8,
            depth_or_array_layers: 1,
        },
        mip_level_count: 1,
        sample_count: 1,
        dimension: wgpu::TextureDimension::D2,
        format: wgpu::TextureFormat::Rgba8Unorm,
        usage: wgpu::TextureUsages::TEXTURE_BINDING,
        view_formats: &[],
    });
    let view = texture.create_view(&Default::default());
    drop(texture);
    let buffer = device.create_buffer(&wgpu::BufferDescriptor {
        label: Some("Test buffer"),
        size: 128,
        usage: wgpu::BufferUsages::COPY_DST,
        mapped_at_creation: false,
    });
    queue.write_buffer(&buffer, 0, &[1; 64]);
    let live = device.take_frame().unwrap().resources;
    assert_eq!(live.live_bytes, 384);
    assert_eq!(live.change.uploaded_bytes, 64);
    drop(view);
    drop(buffer);
    let freed = device.take_frame().unwrap().resources;
    assert_eq!(freed.live_bytes, 0);
    assert_eq!(freed.change.released_bytes, 384);
}
