//! Connects the interface to the window and the GPU.
use crate::hud::Hud;
use crate::pixel;
use winit::window::Window;

/// One drawn interface, ready for the GPU.
#[derive(Default)]
pub struct Frame {
    shapes: Vec<egui::ClippedPrimitive>,
    textures: egui::TexturesDelta,
    pixels_per_point: f32,
}

impl Frame {
    /// The interface in a window of this size, for pictures without a window.
    #[cfg(test)]
    pub fn picture(hud: &mut Hud, size: [u32; 2]) -> Self {
        Self::with_events(hud, size, vec![])
    }

    /// The same after the player did this.
    #[cfg(test)]
    pub fn with_events(hud: &mut Hud, size: [u32; 2], events: Vec<egui::Event>) -> Self {
        let context = pixel::context();
        let scale = scale_for(hud, size) as f32;
        let screen = egui::vec2(size[0] as f32, size[1] as f32) / scale;
        let mut input = egui::RawInput {
            screen_rect: Some(egui::Rect::from_min_size(egui::Pos2::ZERO, screen)),
            ..Default::default()
        };
        let window = input.viewports.entry(egui::ViewportId::ROOT).or_default();
        window.native_pixels_per_point = Some(scale);
        // A panel uses its first pass to measure the layout. Keep both texture
        // updates and paint the shapes from the second pass.
        input.time = Some(0.);
        // Let a changed shortcut settle at the center before the still picture.
        let mut output = context.run_ui(input.clone(), |ui| hud.draw(ui, Some(1.)));
        input.time = Some(1.);
        input.events = events;
        output.append(context.run_ui(input.clone(), |ui| hud.draw(ui, Some(0.))));
        input.events.clear();
        // What is under the mouse is known one frame later.
        output.append(context.run_ui(input, |ui| hud.draw(ui, None)));
        Self {
            shapes: context.tessellate(output.shapes, output.pixels_per_point),
            textures: output.textures_delta,
            pixels_per_point: output.pixels_per_point,
        }
    }
}

pub fn scale_for(hud: &Hud, size: [u32; 2]) -> u32 {
    let fit = pixel::scale(size);
    match hud.settings.hud_scale {
        0 => fit,
        requested => requested.min(fit),
    }
}

/// Collects window events and draws the interface from them.
pub struct Input(egui_winit::State);

impl Input {
    pub fn new(window: &Window, largest_texture: usize) -> Self {
        let context = pixel::context();
        Self(egui_winit::State::new(
            context,
            egui::ViewportId::ROOT,
            window,
            Some(window.scale_factor() as f32),
            None,
            Some(largest_texture),
        ))
    }

    pub fn event(&mut self, window: &Window, event: &winit::event::WindowEvent) {
        let _ = self.0.on_window_event(window, event);
    }

    /// Whether a mouse button is held, so a slider may still be moving.
    pub fn dragging(&self) -> bool {
        self.0.egui_ctx().input(|input| input.pointer.any_down())
    }

    pub fn run(&mut self, window: &Window, hud: &mut Hud, seconds: f32) -> Frame {
        let context = self.0.egui_ctx().clone();
        let scale = scale_for(hud, window.inner_size().into());
        context.set_zoom_factor(scale as f32 / window.scale_factor() as f32);
        let input = self.0.take_egui_input(window);
        // A frame that needs a second pass must not count twice.
        let mut seconds = Some(seconds);
        let output = context.run_ui(input, |ui| hud.draw(ui, seconds.take()));
        // The game hides the mouse while it steers the view.
        if !hud.captured {
            self.0
                .handle_platform_output(window, output.platform_output);
        }
        Frame {
            shapes: context.tessellate(output.shapes, output.pixels_per_point),
            textures: output.textures_delta,
            pixels_per_point: output.pixels_per_point,
        }
    }
}

pub struct Renderer {
    renderer: egui_wgpu::Renderer,
    /// Textures that the previous frame still used.
    unused: Vec<egui::TextureId>,
}

impl Renderer {
    pub fn new(device: &crate::gpu::Device, format: wgpu::TextureFormat) -> Self {
        Self {
            renderer: egui_wgpu::Renderer::new(device, format, Default::default()),
            unused: Vec::new(),
        }
    }

    /// Uploads textures. Call it even if the frame is not drawn, as each is sent once.
    pub fn prepare(
        &mut self,
        device: &crate::gpu::Device,
        queue: &crate::gpu::Queue,
        frame: &mut Frame,
    ) {
        for id in self.unused.drain(..) {
            self.renderer.free_texture(&id);
        }
        for (id, images) in std::mem::take(&mut frame.textures.set) {
            for image in &images {
                #[cfg(diagnostics)]
                queue.upload_untracked(
                    "Interface texture",
                    1,
                    (image.image.width() * image.image.height() * 4) as u64,
                );
                self.renderer.update_texture(device, queue, id, image);
            }
        }
        self.unused.extend(frame.textures.free.drain());
    }

    pub fn draw(
        &mut self,
        device: &crate::gpu::Device,
        queue: &crate::gpu::Queue,
        encoder: &mut crate::gpu::CommandEncoder,
        target: &wgpu::TextureView,
        size: [u32; 2],
        frame: &Frame,
    ) {
        let screen = egui_wgpu::ScreenDescriptor {
            size_in_pixels: size,
            pixels_per_point: frame.pixels_per_point,
        };
        // Only custom paint callbacks return commands, and the interface has none.
        self.renderer
            .update_buffers(device, queue, encoder, &frame.shapes, &screen);
        let mut pass = encoder
            .begin_render_pass(&wgpu::RenderPassDescriptor {
                label: Some("Interface"),
                color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                    view: target,
                    depth_slice: None,
                    resolve_target: None,
                    ops: wgpu::Operations {
                        load: wgpu::LoadOp::Load,
                        store: wgpu::StoreOp::Store,
                    },
                })],
                depth_stencil_attachment: None,
                timestamp_writes: None,
                occlusion_query_set: None,
                multiview_mask: None,
            })
            .forget_lifetime();
        #[cfg(diagnostics)]
        pass.unseen(frame.shapes.len());
        self.renderer.render(&mut pass, &frame.shapes, &screen);
    }
}

#[cfg(test)]
#[test]
fn carousel_scale_applies_to_the_whole_frame_and_respects_window_bounds() {
    let scale = |hud: &mut Hud, size| {
        let mut frame = Frame::picture(hud, size);
        frame.textures.clear();
        frame.pixels_per_point
    };
    let mut hud = Hud::default();
    assert_eq!(scale(&mut hud, [1920, 1080]), 3.);
    hud.settings.hud_scale = 2;
    assert_eq!(scale(&mut hud, [1920, 1080]), 2.);
    assert_eq!(scale(&mut hud, [480, 360]), 1.);
}
