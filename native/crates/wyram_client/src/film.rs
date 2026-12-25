//! The world is drawn with light that may be brighter than a screen can show. This turns
//! the finished picture into colors for the screen.
use crate::Recorder;
use crate::effects::Feel;
use crate::fog::{self, depth_entry, texture_entry};
use crate::light::View;
use crate::sky::Mood;

pub const FORMAT: wgpu::TextureFormat = wgpu::TextureFormat::Rgba16Float;
const FLOAT: wgpu::TextureSampleType = wgpu::TextureSampleType::Float { filterable: false };

pub struct Film {
    layout: wgpu::BindGroupLayout,
    pipeline: wgpu::RenderPipeline,
    mood: wgpu::Buffer,
    pub view: wgpu::TextureView,
    group: wgpu::BindGroup,
}

impl Film {
    pub fn new(
        device: &wgpu::Device,
        screen: wgpu::TextureFormat,
        size: [u32; 2],
        depth: &wgpu::TextureView,
        fog: &fog::Views,
    ) -> Self {
        let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("Film layout"),
            entries: &[
                texture_entry(0, FLOAT),
                depth_entry(2),
                texture_entry(3, FLOAT),
                texture_entry(4, FLOAT),
                texture_entry(5, FLOAT),
                wgpu::BindGroupLayoutEntry {
                    binding: 1,
                    visibility: wgpu::ShaderStages::FRAGMENT,
                    ty: wgpu::BindingType::Buffer {
                        ty: wgpu::BufferBindingType::Uniform,
                        has_dynamic_offset: false,
                        min_binding_size: None,
                    },
                    count: None,
                },
            ],
        });
        let mood = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("Exposure"),
            size: 80,
            usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let shader = device.create_shader_module(wgpu::include_wgsl!("film.wgsl"));
        let pipeline_layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("Film layout"),
            bind_group_layouts: &[Some(&layout)],
            immediate_size: 0,
        });
        let pipeline = device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
            label: Some("Film pipeline"),
            layout: Some(&pipeline_layout),
            vertex: wgpu::VertexState {
                module: &shader,
                entry_point: Some("vs_main"),
                compilation_options: Default::default(),
                buffers: &[],
            },
            fragment: Some(wgpu::FragmentState {
                module: &shader,
                entry_point: Some("fs_main"),
                compilation_options: Default::default(),
                targets: &[Some(screen.into())],
            }),
            primitive: Default::default(),
            depth_stencil: None,
            multisample: Default::default(),
            multiview_mask: None,
            cache: None,
        });
        let (view, group) = Self::frame(device, &layout, &mood, size, depth, fog);
        Self {
            layout,
            pipeline,
            mood,
            view,
            group,
        }
    }

    fn frame(
        device: &wgpu::Device,
        layout: &wgpu::BindGroupLayout,
        mood: &wgpu::Buffer,
        [width, height]: [u32; 2],
        depth: &wgpu::TextureView,
        fog: &fog::Views,
    ) -> (wgpu::TextureView, wgpu::BindGroup) {
        let view = device
            .create_texture(&wgpu::TextureDescriptor {
                label: Some("Film"),
                size: wgpu::Extent3d {
                    width,
                    height,
                    depth_or_array_layers: 1,
                },
                mip_level_count: 1,
                sample_count: 1,
                dimension: wgpu::TextureDimension::D2,
                format: FORMAT,
                usage: wgpu::TextureUsages::RENDER_ATTACHMENT
                    | wgpu::TextureUsages::TEXTURE_BINDING,
                view_formats: &[],
            })
            .create_view(&wgpu::TextureViewDescriptor::default());
        let group = device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("Film"),
            layout,
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: wgpu::BindingResource::TextureView(&view),
                },
                wgpu::BindGroupEntry {
                    binding: 1,
                    resource: mood.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 2,
                    resource: wgpu::BindingResource::TextureView(depth),
                },
                wgpu::BindGroupEntry {
                    binding: 3,
                    resource: wgpu::BindingResource::TextureView(&fog.fog),
                },
                wgpu::BindGroupEntry {
                    binding: 4,
                    resource: wgpu::BindingResource::TextureView(&fog.corners),
                },
                wgpu::BindGroupEntry {
                    binding: 5,
                    resource: wgpu::BindingResource::TextureView(&fog.clouds),
                },
            ],
        });
        (view, group)
    }

    pub fn resize(
        &mut self,
        device: &wgpu::Device,
        size: [u32; 2],
        depth: &wgpu::TextureView,
        fog: &fog::Views,
    ) {
        (self.view, self.group) = Self::frame(device, &self.layout, &self.mood, size, depth, fog);
    }

    /// Eyes get used to the dark, where they see less color. Tells also whether clouds come
    /// before the fog, as they do for an eye above it.
    pub fn expose(&self, queue: &wgpu::Queue, mood: &Mood, clouds_first: bool) {
        let first = f32::from(u8::from(clouds_first));
        let values = [mood.exposure, mood.saturation, first, 0.0];
        queue.write_buffer(&self.mood, 0, bytemuck::cast_slice(&values));
    }

    /// Where the lines of a rush run across this view.
    pub fn rush(&self, queue: &wgpu::Queue, view: &View, feel: &Feel) {
        let [right, up] = view.sides();
        let values = [
            right.extend(feel.lines),
            up.extend(feel.travelled),
            view.ahead.extend(0.0),
            feel.way.extend(0.0),
        ]
        .map(|value| value.to_array());
        queue.write_buffer(&self.mood, 16, bytemuck::cast_slice(&values));
    }

    pub fn develop(&self, recorder: Recorder<'_>, screen: &wgpu::TextureView) {
        let mut pass = recorder
            .encoder
            .begin_render_pass(&wgpu::RenderPassDescriptor {
                label: Some("Film"),
                color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                    view: screen,
                    depth_slice: None,
                    resolve_target: None,
                    ops: wgpu::Operations {
                        load: wgpu::LoadOp::Clear(wgpu::Color::BLACK),
                        store: wgpu::StoreOp::Store,
                    },
                })],
                depth_stencil_attachment: None,
                #[cfg(diagnostics)]
                timestamp_writes: recorder.timestamps,
                #[cfg(not(diagnostics))]
                timestamp_writes: None,
                occlusion_query_set: None,
                multiview_mask: None,
            });
        pass.set_pipeline(&self.pipeline);
        pass.set_bind_group(0, &self.group, &[]);
        pass.draw(0..3, 0..1);
    }
}
