//! Volumetric fog, clouds in front of the land, and the shade in corners. They only need what
//! the depth of the picture tells, so they run after the world is drawn and at half its size.
use crate::light;

#[cfg(test)]
#[path = "fog_tests.rs"]
mod tests;

const FOG: wgpu::TextureFormat = wgpu::TextureFormat::Rgba16Float;
const CORNERS: wgpu::TextureFormat = wgpu::TextureFormat::Rg8Unorm;

/// What the film needs of a pass for a picture of one size.
pub struct Views {
    pub fog: crate::gpu::TextureView,
    pub clouds: crate::gpu::TextureView,
    pub corners: crate::gpu::TextureView,
    group: crate::gpu::BindGroup,
}

pub struct Fog {
    layout: wgpu::BindGroupLayout,
    pipeline: crate::gpu::RenderPipeline,
    pub views: Views,
}

pub fn depth_entry(binding: u32) -> wgpu::BindGroupLayoutEntry {
    texture_entry(binding, wgpu::TextureSampleType::Depth)
}

pub fn texture_entry(
    binding: u32,
    sample_type: wgpu::TextureSampleType,
) -> wgpu::BindGroupLayoutEntry {
    wgpu::BindGroupLayoutEntry {
        binding,
        visibility: wgpu::ShaderStages::FRAGMENT,
        ty: wgpu::BindingType::Texture {
            sample_type,
            view_dimension: wgpu::TextureViewDimension::D2,
            multisampled: false,
        },
        count: None,
    }
}

impl Fog {
    pub fn new(
        device: &crate::gpu::Device,
        light: &wgpu::BindGroupLayout,
        depth: &crate::gpu::TextureView,
        size: [u32; 2],
    ) -> Self {
        let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("Fog layout"),
            entries: &[depth_entry(0)],
        });
        let pipeline = Self::pipeline(device, &layout, light, include_str!("fog.wgsl"));
        let views = Self::views(device, &layout, depth, size);
        Self {
            layout,
            pipeline,
            views,
        }
    }

    fn pipeline(
        device: &crate::gpu::Device,
        layout: &wgpu::BindGroupLayout,
        light: &wgpu::BindGroupLayout,
        source: &str,
    ) -> crate::gpu::RenderPipeline {
        let shader = light::shader(device, "Fog shader", source);
        let pipeline_layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("Fog layout"),
            bind_group_layouts: &[Some(layout), None, Some(light)],
            immediate_size: 0,
        });
        device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
            label: Some("Fog pipeline"),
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
                targets: &[Some(FOG.into()), Some(CORNERS.into()), Some(FOG.into())],
            }),
            primitive: Default::default(),
            depth_stencil: None,
            multisample: Default::default(),
            multiview_mask: None,
            cache: None,
        })
    }

    #[cfg(all(test, diagnostics))]
    pub fn compare(
        &mut self,
        device: &crate::gpu::Device,
        light: &wgpu::BindGroupLayout,
        source: &str,
    ) {
        self.pipeline = Self::pipeline(device, &self.layout, light, source);
    }

    fn views(
        device: &crate::gpu::Device,
        layout: &wgpu::BindGroupLayout,
        depth: &crate::gpu::TextureView,
        [width, height]: [u32; 2],
    ) -> Views {
        let view = |label, format| {
            device
                .create_texture(&wgpu::TextureDescriptor {
                    label: Some(label),
                    size: wgpu::Extent3d {
                        width: width.div_ceil(2).max(1),
                        height: height.div_ceil(2).max(1),
                        depth_or_array_layers: 1,
                    },
                    mip_level_count: 1,
                    sample_count: 1,
                    dimension: wgpu::TextureDimension::D2,
                    format,
                    usage: wgpu::TextureUsages::RENDER_ATTACHMENT
                        | wgpu::TextureUsages::TEXTURE_BINDING,
                    view_formats: &[],
                })
                .create_view(&wgpu::TextureViewDescriptor::default())
        };
        Views {
            fog: view("Fog", FOG),
            clouds: view("Clouds", FOG),
            corners: view("Corners", CORNERS),
            group: device.create_bind_group(&wgpu::BindGroupDescriptor {
                label: Some("Fog"),
                layout,
                entries: &[wgpu::BindGroupEntry {
                    binding: 0,
                    resource: wgpu::BindingResource::TextureView(depth),
                }],
            }),
        }
    }

    pub fn resize(
        &mut self,
        device: &crate::gpu::Device,
        depth: &crate::gpu::TextureView,
        size: [u32; 2],
    ) {
        self.views = Self::views(device, &self.layout, depth, size);
    }

    pub fn draw(&self, encoder: &mut crate::gpu::CommandEncoder, light: &crate::gpu::BindGroup) {
        let target = |view| {
            Some(wgpu::RenderPassColorAttachment {
                view,
                depth_slice: None,
                resolve_target: None,
                ops: wgpu::Operations {
                    load: wgpu::LoadOp::Clear(wgpu::Color::BLACK),
                    store: wgpu::StoreOp::Store,
                },
            })
        };
        let mut pass = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
            label: Some("Fog"),
            color_attachments: &[
                target(&self.views.fog),
                target(&self.views.corners),
                target(&self.views.clouds),
            ],
            ..Default::default()
        });
        pass.set_pipeline(&self.pipeline);
        pass.set_bind_group(0, &self.views.group, &[]);
        pass.set_bind_group(2, light, &[]);
        pass.draw(0..3, 0..1);
    }
}
