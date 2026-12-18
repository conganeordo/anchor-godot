use godot::prelude::*;
struct Extension;
#[gdextension]
unsafe impl ExtensionLibrary for Extension {}

use anchor_runtime::{EngineRig, Point};

#[derive(GodotClass)]
#[class(base=RefCounted,init)]
struct AnchorCore {
    rig: Option<EngineRig>,
}

fn unpack(input: &PackedVector2Array) -> Vec<Point> {
    input.as_slice().iter().map(|p| [p.x, p.y]).collect()
}

fn pack(result: Result<Vec<Point>, String>) -> PackedVector2Array {
    match result {
        Ok(points) => points
            .into_iter()
            .map(|[x, y]| Vector2::new(x, y))
            .collect(),
        Err(e) => {
            godot_error!("{e}");
            PackedVector2Array::new()
        }
    }
}

#[godot_api]
impl AnchorCore {
    #[func]
    fn compile_project(&mut self, json: GString) -> GString {
        match EngineRig::load(json.to_string().as_bytes()) {
            Ok(r) => {
                self.rig = Some(r);
                GString::new()
            }
            Err(e) => GString::from(&e),
        }
    }

    #[func]
    fn sample(
        &mut self,
        clip: GString,
        t: f64,
        fade: f64,
        start: bool,
        smooth: bool,
    ) -> PackedVector2Array {
        let Some(r) = self.rig.as_mut() else {
            return PackedVector2Array::new();
        };
        pack(r.sample(&clip.to_string(), t, fade, start, smooth))
    }

    #[func]
    fn set_overlays(&mut self, json: GString) -> bool {
        let Some(r) = self.rig.as_mut() else {
            return false;
        };
        let Ok(items) = serde_json::from_str(&json.to_string()) else {
            return false;
        };
        r.overlays(items).is_ok()
    }

    #[func]
    fn warp(
        &self,
        layer: i64,
        positions: PackedVector2Array,
        x: Vector2,
        soft: bool,
        transform: Vector2,
    ) -> Vector2 {
        let pt = self
            .rig
            .as_ref()
            .and_then(|r| {
                r.warp(
                    layer as usize,
                    &unpack(&positions),
                    [x.x, x.y],
                    soft,
                    [transform.x, transform.y],
                )
            })
            .unwrap_or_default();
        Vector2::new(pt[0], pt[1])
    }

    #[func]
    fn mesh(
        &self,
        layer: i64,
        t: f64,
        positions: PackedVector2Array,
        transform: Vector2,
        callback: Callable,
    ) -> PackedVector2Array {
        let Some(r) = self.rig.as_ref() else {
            return PackedVector2Array::new();
        };
        pack(r.mesh(
            layer as usize,
            t as f32,
            &unpack(&positions),
            [transform.x, transform.y],
            |i, pts| {
                if !callback.is_valid() {
                    return;
                }
                let result =
                    callback.call(&[(i as i64).to_variant(), pack(Ok(pts.to_vec())).to_variant()]);
                if let Ok(values) = result.try_to::<PackedVector2Array>() {
                    if values.len() == pts.len() {
                        pts.copy_from_slice(&unpack(&values));
                        return;
                    }
                }
                godot_error!("Anchor effect changed vertex count or returned invalid vertices");
            },
        ))
    }

    #[func]
    fn solve(
        &self,
        t: f64,
        positions: PackedVector2Array,
        ids: PackedInt32Array,
        values: PackedVector2Array,
        mode: GString,
    ) -> PackedVector2Array {
        let Some(r) = self.rig.as_ref() else {
            return PackedVector2Array::new();
        };
        let targets: Vec<_> = ids
            .as_slice()
            .iter()
            .zip(unpack(&values))
            .map(|(&id, p)| (id as usize, p))
            .collect();
        pack(r.solve(t as f32, &unpack(&positions), &targets, &mode.to_string()))
    }

    #[func]
    fn interpolate(
        &self,
        a: PackedVector2Array,
        b: PackedVector2Array,
        t: f64,
    ) -> PackedVector2Array {
        pack(Ok(anchor_runtime::interpolate(
            &unpack(&a),
            &unpack(&b),
            t as f32,
        )))
    }
    #[func]
    fn advance_clock(
        &self,
        json: GString,
        old: f64,
        end: f64,
        length: f64,
        looping: bool,
    ) -> VarDictionary {
        let mut result = VarDictionary::new();
        let events = match serde_json::from_str::<Vec<anchor_runtime::Event>>(&json.to_string()) {
            Ok(events) => events,
            Err(e) => {
                godot_error!("Invalid event: {e}");
                return result;
            }
        };
        match anchor_runtime::advance_clock(&events, old, end, length, looping) {
            Ok((frame, tick)) => {
                let hits: PackedStringArray = tick.events.into_iter().map(GString::from).collect();
                result.set("events", &hits);
                result.set("frame", frame);
                result.set("finished", tick.finished);
            }
            Err(e) => {
                godot_error!("{e}");
            }
        }
        result
    }
}
