//! A shared planting grid for seven forms of tree. Profiles are sampled in world
//! coordinates so a bank or a stand can cross a chunk and keep its character.
use super::{
    Biome, Column, Feature, Field, Generator, Ground, Realm, caverns::Nearby, noise, structures,
};

pub(super) const SPREADING: u8 = 7;
const SLENDER: u8 = 8;
const STOOL: u8 = 9;
const TIERED: u8 = 10;
const WEEPING: u8 = 11;
const PAIRED: u8 = 12;
const VASE: u8 = 13;

#[derive(Clone, Debug)]
pub struct Grove {
    pub stands: Field,
    pub magic: Field,
    pub fringe: [u16; 7],
    pub floor: [u16; 11],
    pub beds: [u16; 11],
    pub lantern: u16,
}

pub(super) fn valid(b: &Biome) -> bool {
    let trees = || {
        b.features
            .iter()
            .filter(|f| (SPREADING..=VASE).contains(&f.kind))
    };
    let Some(grove) = &b.grove else {
        return trees().next().is_none();
    };
    let Some(first) = trees().next() else {
        return false;
    };
    b.realm == Realm::Surface
        && grove.stands.valid()
        && grove.magic.valid()
        && !grove.fringe.contains(&0)
        && !grove.beds.contains(&0)
        && !grove.floor.contains(&0)
        && grove.lantern != 0
        && trees().all(|f| f.spacing == first.spacing)
        && (SPREADING..=VASE).all(|kind| trees().filter(|f| f.kind == kind).count() == 1)
}

#[derive(Clone, Copy, Debug, PartialEq)]
enum Site {
    Glade,
    Nursery,
    Bank,
    Waterline,
}

#[derive(Clone, Copy, Debug)]
pub(super) struct Stand {
    pub ground: Ground,
    site: Site,
    limestone: bool,
}

impl Generator {
    pub(super) fn stand(
        &self,
        land: usize,
        climate: [f64; 6],
        p: [f64; 3],
        top: i32,
    ) -> Option<Stand> {
        let b = &self.settings.biomes[land];
        let grove = b.grove.as_ref()?;
        let height = top - self.settings.sea_level;
        if height <= 0 {
            return None;
        }
        let [warm, wet, _, erosion, _, tectonics] = climate;
        let rolling = noise::sample(self.seed, grove.stands, p);
        let bed = noise::sample(
            self.seed,
            Field {
                salt: grove.stands.salt ^ 0x524f_434b,
                scale: 480.,
                octaves: 2,
            },
            p,
        );
        let [
            sand,
            sandstone,
            gravel,
            clay,
            slate,
            lime,
            cobbles,
            sandy_grass,
            mud,
            clay_grass,
            gravel_grass,
        ] = grove.beds;
        // A drainage line within a broad, sheltered bench. Low coastal bars also
        // have a water table. Mountain shoulders can keep birch above a wet valley.
        let drainage =
            rolling + 0.40 * (wet - 0.5) + 0.13 * (erosion - 0.5) - f64::from(height) * 0.001;
        let site = if height <= 2 {
            Site::Waterline
        } else if drainage > 0.61 || (height <= 9 && wet > 0.44) {
            Site::Bank
        } else if rolling + 0.46 * (warm - 0.5) < 0.38 || height > 116 {
            Site::Nursery
        } else {
            Site::Glade
        };
        let rock = match bed + 0.13 * (tectonics - 0.5) {
            v if v < 0.23 => lime,
            v if v < 0.43 => sandstone,
            v if v > 0.76 => slate,
            _ => b.rock,
        };
        let limestone = rock == lime;
        let soil = match site {
            Site::Bank => clay,
            Site::Waterline if wet > 0.5 => clay,
            Site::Waterline => cobbles,
            Site::Nursery if rock == b.rock && bed > 0.60 => gravel,
            Site::Nursery => sand,
            Site::Glade if rock == sandstone => sand,
            Site::Glade => b.soil,
        };
        // The green top and the sides belong to the soil in this very column.
        let surface = match site {
            Site::Waterline if wet > 0.56 => mud,
            Site::Waterline if bed > 0.5 => cobbles,
            Site::Waterline => gravel,
            _ if soil == sand => sandy_grass,
            _ if soil == clay => clay_grass,
            _ if soil == gravel => gravel_grass,
            _ => b.surface,
        };
        Some(Stand {
            ground: Ground {
                top,
                surface,
                soil,
                rock,
            },
            site,
            limestone,
        })
    }
}

/// Only check magic at suitable trunks. A glade still has ordinary oaks among
/// the ones with amber furrows, and a single tree keeps its bark across seams.
pub(super) fn lantern(g: &Generator, b: &Biome, f: &Feature, x: i32, z: i32, hash: u64) -> u16 {
    if f.kind == SPREADING
        && hash & 1 == 0
        && let Some(grove) = &b.grove
    {
        let at = [f64::from(x), 0., f64::from(z)];
        if noise::sample(g.seed, grove.magic, at) > 0.70 {
            return grove.lantern;
        }
    }
    0
}

/// Only the first form visits the grid. Every form gets its actual bounds when
/// instantiated. Scanning with the largest radius keeps outside crowns visible.
pub(super) fn radius(b: &Biome, f: &Feature) -> i32 {
    if f.kind == SPREADING {
        b.features
            .iter()
            .filter(|f| f.kind >= SPREADING)
            .map(|f| f.radius)
            .max()
            .unwrap_or(f.radius)
    } else {
        f.radius
    }
}

pub(super) fn choose<'a>(
    g: &Generator,
    b: &'a Biome,
    column: &Column,
    nearby: &Nearby<'_>,
    [x, z]: [i32; 2],
    hash: u64,
) -> Option<&'a Feature> {
    let stand = column.stand?;
    // A vault requires a real break in the surface. Leave the mouth clear.
    // Even at radius 16 the sampled slot must be in Nearby's 17-block margin.
    let near_slot = |d: i32| {
        [[x - d, z], [x + d, z], [x, z - d], [x, z + d]]
            .into_iter()
            .any(|at| {
                if !nearby.reaches(at) {
                    return false;
                }
                let mut c = g.column(at[0], at[1]);
                nearby.open(at, &mut c);
                c.opening(c.height).is_some()
            })
    };
    let roll = noise::hash(hash, 71, 0, 0) % 100;
    let form = if (stand.limestone && roll < 62) || near_slot(radius_for_slot(b)) {
        VASE
    } else {
        match (stand.site, roll) {
            (Site::Waterline, 0..=54) => WEEPING,
            (Site::Waterline, _) => TIERED,
            (Site::Bank, 0..=47) => STOOL,
            (Site::Bank, 48..=73) => TIERED,
            (Site::Bank, 74..=85) => WEEPING,
            (Site::Bank, _) => SPREADING,
            (Site::Nursery, 0..=57) => SLENDER,
            (Site::Nursery, 58..=84) => PAIRED,
            (Site::Nursery, _) => SPREADING,
            (Site::Glade, 0..=64) => SPREADING,
            (Site::Glade, 65..=83) => STOOL,
            (Site::Glade, 84..=94) => PAIRED,
            (Site::Glade, _) => SLENDER,
        }
    };
    b.features.iter().find(|f| f.kind == form)
}

fn radius_for_slot(b: &Biome) -> i32 {
    b.features
        .iter()
        .map(|f| f.radius)
        .max()
        .map_or(0, |r| (17 - r).min(7))
}

/// A single rooted plant or layer per suitable column. A broad patch decides the
/// group, a second field leaves small gaps, and the last draw breaks up its rim.
impl Generator {
    pub(super) fn herb(
        &self,
        p: [i32; 3],
        column: &Column,
        instances: &[structures::Instance],
    ) -> u16 {
        let [x, y, z] = p;
        let Some(stand) = column.stand else { return 0 };
        if y != column.height + 1 || column.exposed || self.opened([x, y - 1, z], y - 1, column) {
            return 0;
        }
        let Some(grove) = &self.settings.biomes[column.land].grove else {
            return 0;
        };
        // A layer of wet mud ends an eighth below the next cell.
        // Keep that strip open so a plant never hovers over the waterline.
        if stand.site == Site::Waterline && stand.ground.surface == grove.beds[8] {
            return 0;
        }
        let [
            bell,
            bracken,
            reed,
            star,
            comb,
            thorn,
            grass,
            litter,
            moss,
            turf,
            cap,
        ] = grove.floor;
        let seed = self.seed ^ grove.stands.salt;
        let scatter = noise::unit(noise::hash(seed, x, 3, z));
        if scatter > 0.52 {
            return 0;
        }
        // Beside a standing giant, the wall itself supplies shelter. This test
        // uses its cut geometry, so a doorway doesn't count as an intact wall.
        let sheltered = instances.iter().any(|s| {
            s.realm == Realm::Surface
                && !s.buried
                && s.planting.is_none()
                && [[x - 1, y, z], [x + 1, y, z], [x, y, z - 1], [x, y, z + 1]]
                    .into_iter()
                    .any(|q| {
                        structures::block(std::slice::from_ref(s), q) != 0
                            && structures::block(std::slice::from_ref(s), [q[0], y + 2, q[2]]) != 0
                    })
        });
        if sheltered {
            return if scatter < 0.055 {
                cap
            } else if scatter < 0.22 {
                comb
            } else if scatter < 0.37 {
                moss
            } else {
                bracken
            };
        }
        let spot = |scale, salt| {
            noise::sample(
                seed,
                Field {
                    scale,
                    octaves: 2,
                    salt,
                },
                [x as f64, 0., z as f64],
            )
        };
        let patch = spot(18., 0x4c49_5445);
        if patch < 0.24 || scatter > 0.16 + 0.36 * (patch - 0.24) {
            return 0;
        }
        let stripe = spot(6., 0x464c_4f52);
        if stripe < 0.34 {
            return 0;
        }
        if stripe > 0.82 {
            return if patch > 0.60 { thorn } else { turf };
        }
        match stand.site {
            Site::Glade if patch > 0.57 => bell,
            Site::Glade if patch < 0.38 => litter,
            Site::Glade => grass,
            Site::Nursery if patch > 0.67 => moss,
            Site::Nursery if patch > 0.52 => bracken,
            Site::Nursery if patch < 0.38 => litter,
            Site::Nursery => grass,
            Site::Bank if patch > 0.56 => star,
            Site::Bank if stripe > 0.58 => bracken,
            Site::Bank => grass,
            Site::Waterline if stripe > 0.44 => reed,
            Site::Waterline => moss,
        }
    }
}
