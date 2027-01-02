//! A shared planting grid for seven forms of tree. Profiles are sampled in world
//! coordinates so a bank or a stand can cross a chunk and keep its character.
use super::{
    Biome, Column, Feature, Field, Generator, Ground, Realm, caverns::Nearby, noise, structures,
};

struct Habitat {
    warm: f64,
    wet: f64,
    height: i32,
    erosion: f64,
    tectonics: f64,
    rolling: f64,
    bed: f64,
    magic: f64,
    water: f64,
}

struct Profile {
    site: fn(&Habitat) -> u8,
    ground: fn(&Habitat, u8, &Biome, &Grove) -> (u16, u16, u16),
    tree: fn(u8, u64) -> Option<u8>,
    herb: fn(u8, &Grove, f64, f64, f64) -> u16,
}

// Bind every implementation to its permanent profile number in one place.
// Woodland (0) retains its pre-profile site rules and save format.
macro_rules! profiles {
    ($($id:literal => $name:ident),+ $(,)?) => {
        $(mod $name;)+

        fn profile(code: u8) -> Option<&'static Profile> {
            match code {
                $($id => Some(&Profile {
                    site: $name::site,
                    ground: $name::ground,
                    tree: $name::tree,
                    herb: $name::herb,
                }),)+
                _ => None,
            }
        }
    };
}

profiles! {
    1 => grasslands,
    2 => needlewoods,
    3 => wetlands,
    4 => riverlands,
    5 => sinklands,
    6 => boughlands,
    7 => tundra,
    8 => icefields,
    9 => rainforests,
    10 => thornlands,
    11 => red_desert,
    12 => salt_basins,
    13 => firelands,
    14 => high_ranges,
    15 => cloud_forests,
    16 => chalice_fields,
    17 => glass_reefs,
    18 => winter_gardens,
    19 => coasts,
}

fn bare(profile: u8, site: Site) -> bool {
    let Site::Local(site) = site else {
        return false;
    };
    match profile {
        4 => riverlands::bare(site),
        5 => sinklands::bare(site),
        7 => tundra::bare(site),
        8 => icefields::bare(site),
        9 => rainforests::bare(site),
        10 => thornlands::bare(site),
        11 => red_desert::bare(site),
        12 => salt_basins::bare(site),
        13 => firelands::bare(site),
        14 => high_ranges::bare(site),
        15 => cloud_forests::bare(site),
        16 => chalice_fields::bare(site),
        17 => glass_reefs::bare(site),
        18 => winter_gardens::bare(site),
        19 => coasts::bare(site),
        _ => false,
    }
}

pub(super) const SPREADING: u8 = 7;
const SLENDER: u8 = 8;
const STOOL: u8 = 9;
const TIERED: u8 = 10;
const WEEPING: u8 = 11;
const PAIRED: u8 = 12;
pub(super) const VASE: u8 = 13;

#[derive(Clone, Debug)]
pub struct Grove {
    /// 0 is the original Woodland. Other profiles take six local materials.
    pub profile: u8,
    pub local: [u16; 6],
    pub stands: Field,
    pub magic: Field,
    pub fringe: [u16; 7],
    pub floor: [u16; 11],
    pub beds: [u16; 11],
    pub lantern: u16,
}

impl Grove {
    pub(super) fn infill(&self) -> bool {
        matches!(self.profile, 0 | 2 | 6 | 9 | 15)
    }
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
        && match grove.profile {
            0 => grove.local == [0; 6],
            1..=19 => !grove.local.contains(&0),
            _ => false,
        }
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
    Local(u8),
}

#[derive(Clone, Copy, Debug)]
pub(super) struct Stand {
    /// The grove that supplies the planting grid, wood and understory here.
    pub biome: usize,
    pub ground: Ground,
    site: Site,
    limestone: bool,
}

impl Stand {
    pub(super) fn formation(
        &self,
        grove: &Grove,
        same: bool,
        seed: u64,
    ) -> super::formations::Form {
        use super::formations::Form;
        let rock = Form::Rock(self.ground.rock);
        let Site::Local(site) = self.site else {
            return rock;
        };
        if !same {
            return rock;
        }
        let ids = grove.local;
        match grove.profile {
            8 => Form::Rock(ids[1 + (seed % 3) as usize]),
            10 if thornlands::cactus(site) => Form::Cactus,
            11 if red_desert::cactus(site) => Form::Cactus,
            16 if !chalice_fields::bare(site) => Form::Cup {
                stalk: ids[0],
                bowl: ids[chalice_fields::accent(site)],
                rim: ids[if chalice_fields::accent(site) == 3 {
                    1
                } else {
                    3
                }],
            },
            17 => Form::Sail {
                glass: ids[glass_reefs::accent(site)],
                foot: ids[0],
            },
            18 => Form::Arch {
                ice: ids[0],
                edge: ids[winter_gardens::accent(site)],
            },
            _ => rock,
        }
    }
}

impl Generator {
    pub(super) fn stand(
        &self,
        place: &super::Top,
        climate: [f64; 6],
        p: [f64; 3],
    ) -> Option<Stand> {
        // Keep single-grove worlds on their original stand field. On the
        // regional map, smaller patches also soften changes within a family.
        let detail = if place.border.is_some() {
            noise::sample(
                self.seed,
                Field {
                    scale: 13.,
                    octaves: 3,
                    salt: 0x4544_4745,
                },
                p,
            ) - 0.5
        } else {
            0.
        };
        let home = self.stand_for(place.land, place, climate, p, detail)?;
        let Some(border) = &place.border else {
            return Some(home);
        };
        // No forest planted through a pool, mud layer or open limestone lip.
        if place.height <= self.settings.sea_level + 2
            || place.rim
            || place.height >= self.settings.sea_level + 360
        {
            return Some(home);
        }
        let (soil, plants) = border.borrow(self.seed, p, detail);
        if !soil && !plants {
            return Some(home);
        }
        let other = self.stand_for(border.neighbor, place, climate, p, detail)?;
        let bed = if soil { other } else { home };
        let mut stand = if plants { other } else { home };
        // A bare deposit stays open, even where another stand leans over it.
        if bed.biome != stand.biome {
            let grove = self.settings.biomes[bed.biome].grove.as_ref()?;
            if bed.ground.surface == grove.beds[8]
                || bed.ground.surface == bed.ground.rock
                || bare(grove.profile, bed.site)
            {
                stand = bed;
            }
        }
        // Keep each cap paired with its own subsoil. Rock stays with the hill.
        stand.ground = Ground {
            rock: home.ground.rock,
            ..bed.ground
        };
        Some(stand)
    }

    fn stand_for(
        &self,
        biome: usize,
        place: &super::Top,
        climate: [f64; 6],
        p: [f64; 3],
        detail: f64,
    ) -> Option<Stand> {
        let top = place.height;
        let b = &self.settings.biomes[biome];
        let grove = b.grove.as_ref()?;
        let height = top - self.settings.sea_level;
        if height <= 0 && !matches!(grove.profile, 3 | 4 | 19) {
            return None;
        }
        let [warm, wet, _, erosion, _, tectonics] = climate;
        let rolling = (noise::sample(self.seed, grove.stands, p) + 0.30 * detail).clamp(0., 1.);
        let bed = noise::sample(
            self.seed,
            Field {
                salt: grove.stands.salt ^ 0x524f_434b,
                scale: 480.,
                octaves: 2,
            },
            p,
        );
        if let Some(rules) = profile(grove.profile) {
            let habitat = Habitat {
                warm: warm + 0.048 * detail,
                wet: wet + 0.080 * detail,
                erosion,
                tectonics,
                height,
                rolling,
                bed,
                magic: noise::sample(self.seed, grove.magic, p),
                water: if place.border.is_some() && matches!(grove.profile, 1 | 4) {
                    riverlands::flood(place.water, height, detail)
                } else {
                    place.water
                },
            };
            let variant = if place.rim {
                sinklands::RIM
            } else {
                (rules.site)(&habitat)
            };
            let (surface, soil, rock) = (rules.ground)(&habitat, variant, b, grove);
            return Some(Stand {
                biome,
                ground: Ground {
                    top,
                    surface,
                    soil,
                    rock,
                },
                site: Site::Local(variant),
                limestone: false,
            });
        }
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
            Site::Local(_) => unreachable!(),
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
            biome,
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
        && grove.profile == 0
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
    if column.height >= g.settings.sea_level + 360 && g.realms[Realm::Surface as usize].len() == 20
    {
        return None;
    }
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
    let form = if let Site::Local(site) = stand.site {
        (profile(b.grove.as_ref()?.profile)?.tree)(site, roll)?
    } else if (stand.limestone && roll < 62) || near_slot(radius_for_slot(b)) {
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
            (Site::Local(_), _) => unreachable!(),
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
        let Some(grove) = &self.settings.biomes[stand.biome].grove else {
            return 0;
        };
        // A layer of wet mud ends an eighth below the next cell.
        // Keep that strip open so a plant never hovers over the waterline.
        if stand.ground.surface == grove.beds[8] || column.height <= column.water_level(self) {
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
        if let Site::Local(site) = stand.site {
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
            let rules = profile(grove.profile).expect("validated grove profile");
            return (rules.herb)(
                site,
                grove,
                spot(18., 0x4c49_5445),
                spot(6., 0x464c_4f52),
                scatter,
            );
        }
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
            Site::Local(_) => unreachable!(),
        }
    }
}
