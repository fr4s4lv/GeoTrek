import Foundation

/// Nomi propri di stelle approvati dalla IAU (Working Group on Star Names), con il testo esplicativo della lista
/// «List of proper names of stars» di Wikipedia (licenza CC BY-SA 4.0). I testi esplicativi sono in inglese.
struct IAUName: Identifiable {
    let id: Int
    let name: String
    let designation: String
    let constellationLatin: String
    let origin: String
    let exoYear: String          // anno della campagna NameExoWorlds, se è un nome di quella campagna
    let starID: String           // scheda completa nel catalogo con coordinate, se esiste
    let note: String

    var isExoWorlds: Bool { !exoYear.isEmpty }

    var constellationItalian: String {
        IAUCatalog.constellationByLatin[IAUCatalog.key(constellationLatin)]?.italian ?? constellationLatin
    }
}

enum IAUCatalog {
    static func key(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US"))
            .filter { $0.isLetter || $0.isNumber }
    }

    static let constellationByLatin: [String: ConstellationInfo] = Dictionary(
        ConstellationCatalog.all.map { (key($0.latin), $0) }, uniquingKeysWith: { a, _ in a })

    static let all: [IAUName] = {
        var out: [IAUName] = []
        let lines = raw.split(separator: "\n", omittingEmptySubsequences: true)
        for (i, line) in lines.enumerated() {
            let f = line.split(separator: "|", maxSplits: 6, omittingEmptySubsequences: false).map(String.init)
            guard f.count == 7 else { continue }
            out.append(IAUName(id: i, name: f[0], designation: f[1], constellationLatin: f[2], origin: f[3],
                               exoYear: f[4], starID: f[5], note: f[6]))
        }
        return out
    }()

    static let origins: [String] = Array(Set(all.map { $0.origin })).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }

    // nome|designazione|costellazione|origine|anno NameExoWorlds|scheda|nota
    private static let raw = #"""
Absolutno|XO-5|Lynx|ceco|2019||Czech proposal: A fictional substance in the novel Továrna na absolutno by Karel Čapek.
Acamar|θ1 Eridani A|Eridanus|arabo||acamar|
Achernar|α Eridani A|Eridanus|arabo||achernar|Arabic: آخر النهر ʾāẖir an-nahr (River's end)
Achird|η Cassiopeiae A|Cassiopeia|slovacco (1950)|||Apparently first applied to η Cassiopeiae in the Skalnate Pleso Atlas of the Heavens published in 1950, but is not known prior to that.
Acrab|β1 Scorpii Aa|Scorpius|arabo||acrab|The traditional name of the β Scorpii system has been rendered Akrab and Elakrab, derived (like Acrab) from Arabic: العقرب al-ʿaqrab ('the scorpion').
Acrux|α Crucis Aa|Crux|americano||acrux|"Acrux" is a modern contraction of the Bayer designation, coined by astronomer Elijah Hinsdale Burritt (1794–1838).
Acubens|α Cancri A|Cancer|arabo||acubens|The name was originally Arabic: الزبانى az-zubāná ('the claws').
Adhafera|ζ Leonis|Leo|arabo||adhafera|Also called Aldhafera. The name is originally from Arabic: الضفيرة aḍ-ḍafīra ('the braid (or curl, or strand)' [of the lion's mane]).
Adhara|ε Canis Majoris A|Canis Major|arabo||adhara|The name is originally from Arabic: عذارى ʿaḏārá ('virgins'). In the Calendarium of Al Achsasi Al Mouakket, it is designated أول العذاري ʾawwil al-ʿaḏāriyy, translated into Latin as Prima Virginum ('first virgin').
Adhil|ξ Andromedae|Andromeda|arabo|||The name was originally Arabic: الذيل aḏ-ḏayl (the train, lit. 'the tail').
Aerostaticus|ε Microscopii|Microscopium|latino|||From the historical constellation Globus Aerostaticus, the hot air balloon.
Ain|ε Tauri|Taurus|arabo||ain|The name is originally from Arabic: عين ʿayn ('eye') and was reviewed and adopted by the Working Group on Star Names.
Ainalrami|ν1 Sagittarii A|Sagittarius|arabo|||From Arabic: عين الرامي ʿayn ar-rāmī ('eye of the archer').
Aiolos|HD 95086|Carina|greco|2022||Greek proposal; named after Aeolus, a god from Greek mythology.
Al Minliar al Asad|κ Leonis|Leo|arabo|||From Arabic: أل مينلير أل أسد 'al mynilir 'al 'asad ('lion's nose')
Aladfar|η Lyrae Aa|Lyra|arabo|||The name is originally from Arabic: الأظفر al-ʾuẓfur ('the talons' [of the swooping eagle]), shared with μ Lyrae (Alathfar).
Alasia|HD 168746|Serpens|cipriota|2019||Cypriot proposal; first historically recorded name of Cyprus (mid-15th century).
Alawaidh|ν2 Draconis|Draco|arabo|||From the Arabic asterism al-ʿAwāʾidh (العَوائِذ), the Mother Camels, including this and three other stars. Also called Kuma in Antonín Bečvář's 1948 star atlas, Atlas Coeli Skalnaté Pleso.
Alaybasan|β Trianguli A|Triangulum|arabo|||From the Arabic asterism Al-Aybasān (الأيبسان), the Two Joints.
Albaldah|π Sagittarii A|Sagittarius|arabo||albaldah|The name is originally from Arabic: البلدة al-balda ('town'). In the Calendarium of Al Achsasi Al Mouakket, it is designated نير البلدة nayyir al-baldah, translated into Latin as Lucida Oppidi ('brightest of the town').
Albali|ε Aquarii|Aquarius|arabo|||The name is originally from Arabic: البالع al-bāliʿ ('the swallower').
Albireo|β1 Cygni Aa|Cygnus|incerta||albireo|The source of the name Albireo is not entirely clear.
Alchiba|α Corvi A|Corvus|arabo||alchiba|From Arabic: الخباء al-ẖibāʾ ('tent'). In the Calendarium of Al Achsasi Al Mouakket, it is designated المنخر الغراب al-manẖar al-ġurāb, translated into Latin as Rostrum Corvi ('beak of the crow').
Alcor|80 Ursae Majoris Ca|Ursa Major|arabo||alcor|From Arabic: الخوار al‑ẖawwār ('the faint one').
Alcyone|η Tauri A|Taurus|greco||alcyone|Member of the Pleiades open star cluster (M45). Alcyone (Ancient Greek: Ἀλκυόνη Alkuonē) was one of the Pleiades sisters in Greek mythology.
Aldebaran|α Tauri A|Taurus|arabo||aldebaran|The name was originally Arabic: الدبران ad-dabarān ('the follower' [of the Pleiades]).
Alderamin|α Cephei|Cepheus|arabo||alderamin|From Arabic: الذراع اليمين aḏ-ḏirāʿ al-yamīn ('the right arm' ).
Aldhanab|γ Gruis|Grus|arabo||aldhanab|The name was originally الذنب aḏ-ḏanab ('the tail' [of the constellation of the Southern Fish]).
Aldhibah|ζ Draconis A|Draco|arabo||aldhibah|From Arabic: الضباع aḍ-ḍibāʿ ('the hyenas').
Áldu|ε Persei A|Perseus|uralico|||Sámi word for a female reindeer, in reference to the Sámi reindeer constellation Sarvvis.
Aldulfin|ε Delphini|Delphinus|arabo|||Shortening of Arabic: ذنب الدلفين ḏanab ad-dulfīn ('tail of the dolphin').
Alfarasalkamil|ο Andromedae Aa|Andromeda|arabo|||From the Arabic constellation Al-Faras al-Kamil (الفرس الكامل), the Complete Horse.
Alfirk|β Cephei Aa|Cepheus|arabo||alfirk|From Arabic: الفرق al-firq ('the flock'). Name given by Ulugh Beg to the asterism consisting of α, β and η Cephei.
Algedi|α2 Capricorni|Capricornus|arabo||algedi|From Arabic: الجدي al-jady ('the (male) kid'). Alternative traditional names are Al Giedi, Secunda Giedi and Algiedi Secunda.
Algenib|γ Pegasi A|Pegasus|arabo||algenib|From Arabic: الجانب al-jānib ('the flank'). Algenib is also another name for α Persei (Mirfak).
Algieba|γ1 Leonis A|Leo|arabo||algieba|From Arabic: الجبهة al-jabha ('the forehead' ).
Algol|β Persei Aa1|Perseus|arabo||algol|From Arabic: رأس الغول raʾs al-ġūl ('head of the ogre'). In ancient Egypt, the star represented Horus.
Algorab|δ Corvi A|Corvus|arabo||algorab|The traditional name Algorab is derived from Arabic: الغراب al-ġurāb ('the crow').
Alhena|γ Geminorum A|Gemini|arabo||alhena|Derived from Arabic: الهنعة al-hanʿa ('the brand' [on the neck of the camel]).
Alioth|ε Ursae Majoris|Ursa Major|arabo||alioth|Member of the Big Dipper or the Plough (UK). Arabic: alyat al-hamal ('the sheep's fat tail')
Aljanah|ε Cygni Aa|Cygnus|arabo|||Traditional name Gienah from the Arabic al janāħ (Arabic: جناح) meaning 'the wing'.
Alkaid|η Ursae Majoris|Ursa Major|arabo||alkaid|Member of the Big Dipper or the Plough (UK).
Alkalurops|μ1 Boötis Aa|Boötes|greco||alkalurops|Traditional name Alkalurops from the Greek (καλαύροψ kalaurops) 'a herdsman's crook or staff'. It has Arabic prefix attached.
Alkaphrah|κ Ursae Majoris A|Ursa Major|arabo|||
Alkarab|υ Pegasi|Pegasus|arabo|||
Alkes|α Crateris|Crater|arabo||alkes|From Arabic: الكاس alkās or Arabic: الكأس alka's ('the cup')
Almaaz|ε Aurigae Aa|Auriga|arabo||almaaz|
Almach|γ Andromedae A|Andromeda|arabo||almach|Derived from Arabic: العناق al-'anāq ('the caracal' (desert lynx))
Almighzal|η Cygni A|Cygnus|arabo|||From al-Mighzal (المِغْزَل), the Wool Spindle, a name of Cygnus in Arab oral tradition.
Alnaamaat|υ Ceti|Cetus|arabo|||From the Arabic asterism Al-Naʿāmāt (النَّعَامَات), 'the ostriches'.
Alnair|α Gruis|Grus|arabo||alnair|
Alnasl|γ2 Sagittarii|Sagittarius|arabo||alnasl|From Arabic: النصل an-naṣl ('the point' [of the archer's arrow]).
Alnilam|ε Orionis|Orion|arabo||alnilam|The middle star in Orion's belt. Derived from Arabic: النظام, romanized: al-niẓām, lit. 'arrangement/string (of pearls)'.
Alnitak|ζ Orionis Aa|Orion|arabo||alnitak|The traditional name, alternately spelled Al Nitak or Alnitah, is from Arabic: النطاق an-niṭāq ('the girdle').
Alniyat|σ Scorpii Aa1|Scorpius|arabo||alniyat|
Alphard|α Hydrae|Hydra|arabo||alphard|
Alphecca|α Coronae Borealis A|Corona Borealis|arabo||alphecca|The name نير الفكة nayyir al-fakka ('bright (star) of the broken' [ring of stars]) is found in the Al Achsasi al Mouakket catalogue (c. 1650).
Alpheratz|α Andromedae Aa|Andromeda|arabo||alpheratz|
Alpherg|η Piscium A|Pisces|arabo|||
Alqiladah|ο Sagittarii|Sagittarius|arabo|||From the Arab asterism al-Qilāda (القِلادَة), the necklace.
Alqubba|β Coronae Australis|Corona Australis|arabo|||From the Arab asterism al-Qubba (القُبَّة), the domed tent.
Alrakis|μ Draconis A|Draco|arabo|||From Arabic: الراقص ar-rāqiṣ ('the dancer'); also spelled Arrakis and Elrakis.
Alrescha|α Piscium A|Pisces|arabo||alrescha|
Alruba|HD 161693|Draco|arabo|||Arabic الربع 'the foal'; at the center of the Mother Camels asterism.
Alrumh|34 Boötis|Boötes|arabo|||From the Arabic asterism Al-Rumḥ (الرُّمْح), the Lance.
Alsafi|σ Draconis|Draco|arabo|||
Alsamaka|β Lacertae|Lacerta|arabo|||From the Arabic asterism Al-Samaka al-Ṣuġrā (السمكة الصغرى, The Smaller Fish).
Alsciaukat|31 Lyncis|Lynx|arabo|||
Alsephina|δ Velorum Aa|Vela|arabo||alsephina|
Alshain|β Aquilae A|Aquila|persiano||alshain|
Alshat|ν Capricorni A|Capricornus|arabo|||
Altair|α Aquilae|Aquila|arabo||altair|From Arabic: (النسر) الطائر (an-nasr) aṭ-ṭāʾir ('the flying' ). Altair is one of the vertices of the Summer Triangle asterism.
Altais|δ Draconis|Draco|arabo||altais|
Alterf|λ Leonis|Leo|arabo|||
Aludra|η Canis Majoris|Canis Major|arabo||aludra|
Alula Australis|ξ Ursae Majoris Aa|Ursa Major|arabo-latino||alulaaustralis|
Alula Borealis|ν Ursae Majoris A|Ursa Major|arabo-latino||alulaborealis|
Alwasl|HD 171034|Sagittarius|arabo|||From the Arabic al-Waṣl (الوَصْل), the joint or connection, a region between two asterisms representing groups of ostriches.
Alya|θ1 Serpentis A|Serpens|arabo|||
Alzirr|ξ Geminorum|Gemini|arabo||alzirr|Alternately spelled Alzir.
Amadioha|HD 43197|Canis Major|nigeriano|2019||Nigerian proposal; named after Amadioha, a god in Igbo mythology.
Amansinaya|WASP-34|Crater|filippino|2019||Philippines proposal. Named after Aman Sinaya, deity of the ocean and protector of fishermen in Tagalog mythology.
Anadolu|WASP-52|Pegasus|turcico|2019||Turkish proposal; refers to the motherland in Turkish culture.
Añañuca|GJ 367|Vela|cileno|2022||Chilean proposal; named for the endemic Chilean wildflower Phycella cyrtanthoides.
Ancha|θ Aquarii|Aquarius|latino|||
Angetenar|τ2 Eridani|Eridanus|arabo|||The name is originally from Arabic: عرجة النهر ʿarjat an-nahr ('the bend of the river').[citation needed]
Aniara|HD 102956|Ursa Major|svedese|2019||Swedish proposal; name of a spaceship in Aniara, the eponymous poem by Harry Martinson.
Ankaa|α Phoenicis|Phoenix|arabo||ankaa|
Anser|α Vulpeculae|Vulpecula|latino||anser|Alternative traditional name is Lucida Anseris.
Antares|α Scorpii A|Scorpius|greco||antares|From Ancient Greek: Ἀντάρης Antarēs ('rival of Ares') (Mars).
Antinous|θ Aquilae A|Aquila|latino|||From the historical constellation Antinous.
Anunitu|ε Andromedae|Andromeda|accadico|||Anunītu, an ancient Mesopotamian goddess whose constellation was visualized in Andromeda and Pisces.
Apamvatsa|74 Virginis|Virgo|indiano|||Apāṃvatsa (अपऻऺवत्स), "calf of the waters", a traditional Indian name.
Apdu|γ Trianguli|Triangulum|egizio|||From the ancient Egyptian constellation Apdu, the Bird.
Arcalís|HD 131496|Boötes|andorrano|2019||Andorran proposal; named after Vallnord, a peak in the north of the country.
Arcturus|α Boötis|Boötes|greco||arcturus|From ancient Greek Ἀρκτοῦρος (Arktouros), "Guardian of the Bear".
Arin-majlep|ε Aquilae Aa|Aquila|marshallese|||From a Marshallese asterism, the "replica of the Big Eye", with the Big Eye being Altair.
Arkab Posterior|β2 Sagittarii|Sagittarius|arabo-latino|||
Arkab Prior|β1 Sagittarii|Sagittarius|arabo-latino||arkabprior|
Arneb|α Leporis|Lepus|arabo||arneb|The traditional name Arneb is from Arabic: أرنب ʾarnab ('hare').(Lepus is Latin for hare.)
Ascella|ζ Sagittarii A|Sagittarius|latino||ascella|Part of the Teapot asterism.
Asellus Australis|δ Cancri|Cancer|latino||asellusaustralis|
Asellus Borealis|γ Cancri|Cancer|latino||asellusborealis|
Asellus Primus|θ Boötis|Boötes|latino|||Latin for 'first donkey colt'.
Asellus Secundus|ι Boötis|Boötes|latino|||Latin for 'second donkey colt'.
Asellus Tertius|κ Boötis|Boötes|latino|||Latin for 'third donkey colt'.
Ashlesha|ε Hydrae A|Hydra|indiano|||Āśleṣā (आश्लेषा), the 9th nakshatra in Indian astronomy.
Aspidiske|ι Carinae|Carina|greco||aspidiske|
Asterope|21 Tauri A|Taurus|greco|||Member of the Pleiades open star cluster (M45). Asterope was one of the Pleiades sisters in Greek mythology.
Asuusiha|τ Herculis|Hercules|manciù|||From the Manchu constellation Asu Usiha (ᠠᠰᡠ ᡠᠰᡳᡥᠠ), a net used to hunt sables.
Atakoraka|WASP-64|Canis Major|togolese|2019||Togolese proposal; means 'the chain of the Atacora', a mountain range.
Athebyne|η Draconis A|Draco|arabo|||
Atik|ο Persei A|Perseus|arabo||atik|
Atlas|27 Tauri Aa1|Taurus|greco||atlas|Member of the Pleiades open star cluster (M45). Atlas was the Titan of endurance and astronomy and the father of the Pleiades sisters in Greek mythology.
Atria|α Trianguli Australis|Triangulum Australe|latino||atria|Contraction of the Bayer designation Alpha Trianguli Australis.
Aurwandilsta|ι Coronae Borealis A|Corona Borealis|norreno|||From the old Norse constellation "Aurvandill's Toe", identified with Corona Borealis.
Avior|ε Carinae A|Carina|latino||avior|Designated "Avior" by His Majesty's Nautical Almanac Office for the Royal Air Force in the 1930s.
Axólotl|HD 224693|Cetus|nahuatl|2019||Mexican proposal. An axolotl is a culturally significant amphibian; the name means 'water animal' in the Nahuatl language.
Ayeyarwady|HD 18742|Eridanus|birmano|2019||Myanmar proposal; named after the Irrawaddy River.
Azelfafage|π1 Cygni|Cygnus|arabo|||Variously reported as from Arabic: السلحفاة as-sulaḥfāh ('turtle'), الطلف الفرس aṭ-ṭilf al-faras ('horse track'), or عزل الدجاجة ʿazal ad-dajāja ('tail of the hen').
Azha|η Eridani|Eridanus|arabo||azha|Originally from Arabic: أدحي (النعام) ʾudḥiyy (an-naʿām) ('nest' [of the ostrich]); later miscopied as أزحى ʾazḥá in medieval manuscripts.
Azmidi|ξ Puppis|Puppis|greco|||Alternatively rendered Asmidiske.
Bade|μ Leporis|Lepus|balinese|||From a Balinese constellation of a Ngaben funeral tower, corresponding to Lepus.
Baekdu|8 Ursae Minoris|Ursa Minor|coreano|2019||South Korean proposal; named after the highest mountain on the Korean peninsula.
Bagu|δ Aurigae A|Auriga|cinese|||From the Chinese constellation Bā Gǔ (Eight Kinds of Crops, 八穀).
Baijiu|ι Piscis Austrini|Piscis Austrinus|cinese|||From the Chinese asterism Bài Jiù (Broken Mortar, 敗臼).
Bajamar Star|2MASS J20555125+4352246|Cygnus|spagnolo|||Named after the Bahamas (Islas de Bajamar), in reference to its position near the North America Nebula.
Bake-eo|γ Ophiuchi|Ophiuchus|marshallese|||Traditional Marshallese name, referring to the Spondylus mussel. Pronounced "bakey-yew"; also written Bake Eo.
Baltesha|γ Coronae Borealis A|Corona Borealis|sumero|||From the ancient Sumerian constellation (MUL.)BAL.TEŠ2.A, the Asterism of Dignity.
Barnard's Star|V2500 Ophiuchi|Ophiuchus|eponimo||barnard|Named after the American astronomer Edward Emerson Barnard, the first to measure its high proper motion.
Baten Kaitos|ζ Ceti Aa|Cetus|arabo||batenkaitos|From Arabic: بطن قيطس batn qaytus ('belly of the sea monster').
Batsũ̀|LHS 3844|Indus|Bribri|2022||Costa Rican proposal; Bribri word for hummingbird.
Bawy|ξ1 Ceti|Cetus|egizio|||From the ancient Egyptian decan Bawy, the Two Souls.
Beehive Proplyd|HH 540|Orion|inglese|||A proplyd resembling a beehive.
Beemim|υ3 Eridani|Eridanus|ebraico|||
Beid|ο1 Eridani|Eridanus|arabo||beid|The name is originally from Arabic: البيض al-bayḍ ('the eggs').
Belel|HD 181342|Sagittarius|senegalese|2019||Senegalese proposal; a rare source of water in the North.
Bélénos|HD 8574|Pisces|francese|2019||French proposal; named after Belenus, a god of light, the Sun and of health in Gaulish mythology.
Bellatrix|γ Orionis|Orion|latino||bellatrix|Latin for 'female warrior'; applied to this star in the 15th century.
Berehynia|HAT-P-15|Perseus|ucraino|2019||Ukrainian proposal. A deity of waters and riverbanks in Slavic religion; now a national goddess – "hearth mother, protectress of the earth".
Betelgeuse|α Orionis A|Orion|arabo||betelgeuse|Derived from Arabic: يد الجوزاء yad al-jawzāʾ ('the hand of Jawzā', a female figure seen in Orion).
Bharani|41 Arietis Aa|Aries|indiano|||Bharani (भरणी), the 2nd nakshatra in Indian astronomy, consisting of three stars of which this is the brightest.
Bibhā|HD 86081|Sextans|indiano|2019||Indian proposal; Bengali pronunciation of Sanskrit Vibha, meaning 'a bright beam of light'.
Bibing|λ Tauri Aa|Taurus|cinese|||From the Chinese star name Bibing (畢柄), the handle of the Net.
Bie|θ Coronae Australis|Corona Australis|cinese|||From the Chinese asterism Biē (鳖, River Turtle).
Biham|θ Pegasi A|Pegasus|arabo||biham|
Blaze Star|T Coronae Borealis|Corona Borealis|inglese||tcrb|"Blaze Star" has been used as a nickname for this recurrent nova since 1866.
Bodu|95 Herculis A|Hercules|cinese|||From the Chinese asterism Bó Dù (帛度, "Textile Ruler").
Bosona|HD 206610|Aquarius|bosniaco|2019||Bosnia and Herzegovina proposal; name of the territory of Bosnia in the 10th century.
Botein|δ Arietis|Aries|arabo|||
Brachium|σ Librae A|Libra|latino|||
Bubup|HD 38283|Mensa|Boonwurrung|2019||Australian proposal; means 'child' in the Boonwurrung language.
Buna|HD 16175|Andromeda|etiope|2019||Ethiopian proposal; a commonly used word for coffee.
Bunda|ξ Aquarii A|Aquarius|arabo|||
Buranun|88 Piscium|Pisces|sumero|||The Sumerian name for the river Euphrates, represented by an ancient constellation in this area.
Butterfly Star|IRAS 04302+2247|Taurus|inglese|||This star is surrounded by a protoplanetary disk that resembles a butterfly's wings.
Calvera|PSR J1412+7922|Ursa Minor|di fantasia|||Named after the villain in the 1960 film The Magnificent Seven, as it was the eighth discovered isolated neutron star, the previously known ones being nicknamed 'The Magnificent Seven'.
Canopus|α Carinae A|Carina|greco||canopus|Ptolemy's Κάνωβος, after Canopus (Kanōpos, Kanōbos), a pilot from Greek mythology, whose name is itself of uncertain etymology.
Capella|α Aurigae Aa|Auriga|latino||capella|The traditional name Capella ('small female goat') is from Latin, and is a diminutive of capra ('female goat').
Caph|β Cassiopeiae|Cassiopeia|arabo||caph|The name is originally Arabic: كف kaff ('palm'), a residue of an old name of Cassiopeia, الكف الخصيب al-kaff al-ẖaḍīb ('the stained hand'); also known as السنام الناقة as-sanām al-nāqa ('the camel's hump').
Castor|α Geminorum Aa|Gemini|greco||castor|
Castula|υ2 Cassiopeiae|Cassiopeia|latino|||
Cebalrai|β Ophiuchi|Ophiuchus|arabo||cebalrai|
Ceibo|HD 63454|Chamaeleon|uruguaiano|2019||Uruguayan proposal; named after Erythrina crista-galli (the native tree that gives rise to the national flower).
Celaeno|16 Tauri|Taurus|greco||celaeno|Member of the Pleiades open star cluster (M45). Celaeno was one of the Pleiades sisters in Greek mythology.
Cervantes|μ Arae|Ara|spagnolo|2015||Named after Miguel de Cervantes Saavedra, the Spanish author of El Ingenioso Hidalgo Don Quixote de la Mancha (Don Quixote).
Cexing|κ Cassiopeiae|Cassiopeia|cinese|||From the Chinese star name Cè (Whip, 策), plus xing meaning star.
Chalawan|47 Ursae Majoris|Ursa Major|thailandese|2015||Named after Chalawan, a mythological crocodile king from a Thai folktale.
Chamukuy|θ2 Tauri Aa|Taurus|maya|||
Chaophraya|WASP-50|Eridanus|thailandese|2019||Thai proposal; named after the Chao Phraya River.
Chara|β Canum Venaticorum|Canes Venatici|greco||chara|
Chasoň|HAT-P-5|Lyra|slovacco|2019||Slovak proposal; an ancient Slovak term for the Sun.
Chechia|HD 192699|Aquila|tunisino|2019||Tunisian proposal; a taqiyah (traditional hat) and national headdress.
Chertan|θ Leonis|Leo|arabo||chertan|Alternative traditional name Chort.
Chugao|ρ Ceti|Cetus|cinese|||From the Chinese asterism Chú Gǎo (蒭藁, Hay).
Citadelle|HD 1502|Pisces|Haitian|2019||Haitian proposal; named after Citadelle Laferrière, a mountaintop fortress and UNESCO World Heritage Site.
Citalá|HD 52265|Monoceros|Nawat|2019||El Salvadorian proposal; means 'river of stars' in the Nawat language.
Cocibolca|HD 4208|Sculptor|Nicaragua|2019||Nicaraguan proposal; named after Lake Nicaragua.
Copernicus|55 Cancri A|Cancer|polacco|2015||In honor of the astronomer Nicolaus Copernicus.
Cor Caroli|α2 Canum Venaticorum Aa|Canes Venatici|latino||corcaroli|Named after Charles I of England by Sir Charles Scarborough.
Cujam|ω Herculis A|Hercules|latino|||Traditional name, variously spelled Kajam. Originally from Latin Caia 'to club'.
Cursa|β Eridani|Eridanus|arabo||cursa|The name is originally from Arabic: الكرسي al-kursiyy ('the chair, footstool').
Custos|BE Camelopardalis|Camelopardalis|latino|||From the historical constellation Custos Messium.
Dabih|β1 Capricorni Aa|Capricornus|arabo||dabih|
Dajiangjunbei|φ Persei A|Perseus|cinese|||From the Chinese constellation Dajiangjun (天大将军, "Celestial Grand General"); the northern star (bei).
Dalim|α Fornacis A|Fornax|arabo|||
Danfeng|L 168-9|Tucana|cinese|2022||Chinese proposal; named after the red phoenix simplified Chinese: 丹凤; traditional Chinese: 丹鳳; pinyin: dānfèng, a bird from Chinese mythology.
Darlugal|ζ Leporis|Lepus|sumero|||From the ancient Sumerian constellation DAR.LUGAL, the Rooster, corresponding to Lepus.
Deltoton|δ Trianguli A|Triangulum|greco|||From an ancient Greek name for Triangulum (Δελτωτόν; the letter Delta: Δ).
Deneb|α Cygni|Cygnus|arabo||deneb|The name is originally from Arabic: ذنب الدجاجة ḏanab ad-dajāja ('tail of the hen').
Deneb Algedi|δ Capricorni Aa|Capricornus|arabo||denebalgedi|
Denebola|β Leonis|Leo|arabo||denebola|
Dhanishta|γ1 Delphini|Delphinus|indiano|||Dhaniṣṭhā (धनिष्ठा), the 23rd nakshatra in Indian astronomy.
Dhanuśarāgra|W Sagittarii Aa1|Sagittarius|indiano|||Dhanuśarāgra (धनुशराग्र), the Arrow, an Indian star name used since the 14th century.
Diadem|α Comae Berenices A|Coma Berenices|latino||diadem|
Dilmun|WASP-121|Puppis|sumero|2022||Bahraini proposal; named after the ancient civilization of the same name.
Dingolay|HD 96063|Leo|Trinidadian|2019||Trinidad and Tobago proposal; means 'to dance, twist and turn', symbolising the national ancestral culture and language.
Diphda|β Ceti|Cetus|arabo||diphda|Arabic for 'frog', from the phrase ضفدع الثاني aḍ-ḍifdaʿ aṯ-ṯānī 'the second frog' (the 'first frog' is Fomalhaut)
Dìwö|WASP-17|Scorpius|Bribri|2019||Costa Rican proposal; means 'the Sun' in the Bribri language.
Diya|WASP-72|Fornax|indiano|2019||Mauritian proposal; named after an oil lamp used on special occasions, including Diwali.
Dofida|HD 117618|Centaurus|Nias|2019||Indonesian proposal; means 'our star' in the Nias language.
Dombay|HAT-P-3|Ursa Major|russo|2019||Russian proposal; named after the Dombay resort region in the North Caucasus.
Dschubba|δ Scorpii A|Scorpius|arabo||dschubba|
Dubhe|α Ursae Majoris A|Ursa Major|arabo||dubhe|Member of the Big Dipper or the Plough (UK).
Dust-Ball|V927 Persei|Perseus|inglese|||This star is embedded in a dusty nebula.
Dziban|ψ1 Draconis A|Draco|arabo|||From the traditional name of Dziban or Dsiban, derived from Arabic: الذئبانِ aḏ-ḏiʾbān ('the two wolves' or 'the two jackals').
Ebla|HD 218566|Pisces|sumero|2019||Syrian proposal; named after Ebla, an early kingdom in Syria.
Edasich|ι Draconis|Draco|arabo||edasich|Common name reviewed and adopted by the Working Group on Star Names.
Electra|17 Tauri|Taurus|greco||electra|Member of the Pleiades open star cluster (M45). Electra was one of the Pleiades sisters in Greek mythology.
Elgafar|φ Virginis A|Virgo|arabo|||
Elkurud|θ Columbae|Columba|arabo|||
Elnath|β Tauri Aa|Taurus|arabo||elnath|Variously El Nath or Alnath, from Arabic: النطح an-naṭḥ ('the butting') (i.e. "the bull's horns").
Eltanin|γ Draconis|Draco|arabo||eltanin|Alternative traditional name of Etamin; both originally from the Arabic constellation name التنين at-tinnīn ('the great serpent'). γ Dra was also one of the "Five Camels" (Latin: Quinque Dromedarii), in Arabic العوائد al‑ʿawāʾid.
Emiw|HD 7199|Tucana|Makhuwa|2019||Mozambique proposal; represents love in the Makhuwa language.
Enduri Senggu|τ Cygni A|Cygnus|manciù|||From the Manchu constellation Enduri Senggu, a hedgehog goddess.
Enif|ε Pegasi|Pegasus|arabo||enif|
Errai|γ Cephei A|Cepheus|arabo|2015|errai|
Fafnir|42 Draconis|Draco|norreno|2015||Named after a Norse mythological dwarf who turned into a dragon.
Fang|π Scorpii Aa|Scorpius|cinese|||From the Chinese name 房 Fáng ('the room').
Fawaris|δ Cygni A|Cygnus|arabo||fawaris|
Felis|HD 85951|Hydra|latino|||From the historical constellation Felis.
Felixvarela|BD−17 63|Cetus|Cuban|2019||Cuban proposal; named after Félix Varela, a noted science teacher.
Fenmu|η Aquarii|Aquarius|cinese|||From the Chinese constellation Fén Mù (Tomb, 墳墓).
Filetdor|WASP-166|Hydra|spagnolo|2022||Spanish proposal; named after a golden sea serpent, the protagonist of a Mallorcan folktale.
Flegetonte|HD 102195|Virgo|italiano|2019||Italian proposal. Named after Phlegethon, an underworld river of fire in Greek mythology in the poem Divina Commedia (The Divine Comedy) by Dante Alighieri.
Flying Saucer|2MASS J16281370-2431391|Ophiuchus|inglese|||This star is surrounded by a protoplanetary disk that resembles a flying saucer.
Fomalhaut|α Piscis Austrini A|Piscis Austrinus|arabo|2015|fomalhaut|The name is originally from Arabic: فم الحوت fum al-ḥawt ('mouth of the fish'). In Persian astrology, this star was called "Haftorang, Watcher of the South", one of the royal stars.
Formosa|HD 100655|Leo|cinese|2019||Chinese Taipei proposal; Latin: Formosa ('beautiful') is a historical name for Taiwan.
Franz|HAT-P-14|Hercules|austriaco|2019||Austrian proposal; named after Franz Joseph I of Austria.
Frosty Leo|IRAS 09371+1212|Leo|inglese|||A star with an unusual spectrum, indicating water ice in its surrounding nebula.
Fulu|ζ Cassiopeiae|Cassiopeia|cinese|||From the Chinese name 附路 Fùlù ('the auxiliary road').
Fumalsamakah|β Piscium|Pisces|arabo|||
Funi|HD 109246|Draco|islandese|2019||Icelandic proposal; an Old Icelandic word meaning 'fire' or 'blaze'.
Furud|ζ Canis Majoris A|Canis Major|arabo||furud|
Fuyue|G Scorpii|Scorpius|cinese|||From the Chinese name Fu Yue.
Gacrux|γ Crucis|Crux|americano||gacrux|The name "Gacrux" is a modern contraction of the Bayer designation.
Gaja|τ Tauri Aa|Taurus|balinese|||From a Balinese constellation of an elephant, corresponding to Taurus.
Gajahmina|η Ceti|Cetus|balinese|||From a Balinese constellation of an elephant-fish, corresponding to Cetus.
Gakyid|HD 73534|Cancer|Bhutanese|2019||Bhutan proposal; means happiness.
Gang|50 Cassiopeiae|Cassiopeia|cinese|||From the Chinese asterism Gàng ("Shaft", 槓).
Gar|GJ 486|Virgo|Basque|2022||Spanish proposal; Basque word for flame.
Garnet Star|μ Cephei|Cepheus|inglese|||Its colour was described as "garnet" by William Herschel. Following Herschel, it was called garnet sidus by Giuseppe Piazzi.
Geminga|PSR B0633+17|Gemini|Lombard|||both a contraction of Gemini gamma-ray source, and a transcription of the words ghè minga (pronounced ), meaning "it's not there" in the Milanese dialect of Lombard.
Genghe|σ Boötis|Boötes|cinese|||From the Chinese asterism Gěnghé (Celestial Lance, 梗河).
Giausar|λ Draconis|Draco|persiano|||Traditional name, variously spelled Gianfar.
Gienah|γ Corvi A|Corvus|arabo||gienah|Also known as Gienah Gurab;[citation needed] the star ε Cygni (Aljanah) was also traditionally known as Gienah.
Ginan|ε Crucis|Crux|wardaman (aborigeno)|||Traditional name in the culture of the Wardaman people of the Northern Territory of Australia.
Gloas|WASP-13|Lynx|Gaelic|2019||British proposal; means 'to shine (like a star)' in the Manx Gaelic language.
Gnomon|WASP-43|Sextans|Romance|2022||Romanian proposal; named after the gnomon.
Gomeisa|β Canis Minoris A|Canis Minor|arabo||gomeisa|
Gouguo|62 Sagittarii|Sagittarius|cinese|||From the Chinese asterism Gŏu Guó (狗国, Territory of Dog).
Graffias|ξ Scorpii|Scorpius|greco||acrab|Possibly from Greek Γραψαῖος "crab"; also once applied to β Scorpii.
Grumium|ξ Draconis A|Draco|greco-latino||grumium|
Guahayona|HAT-P-26|Virgo|taíno|2022||Puerto Rican proposal; named after a trickster from Taíno mythology.
Guansuo|θ Coronae Borealis A|Corona Borealis|cinese|||From the Chinese constellation Guàn Suǒ (Coiled Thong, 贯索).
Gudja|κ Serpentis|Serpens|wardaman (aborigeno)|||
Gumala|HD 179949|Sagittarius|malese|2019||Brunei proposal; a Malay language word referring to a magical stone found in snakes or dragons.
Guniibuu|36 Ophiuchi A|Ophiuchus|Kamilaroi|||Traditional name from the Kamilaroi and Euahlayi people of Australia, referring to the scarlet robin.
Guqi|δ Aquilae A|Aquila|cinese|||From the Chinese asterism Gŭ Qí (Drum Flag, 鼓旗).
Hadar|β Centauri Aa|Centaurus|arabo||hadar|
Haedus|η Aurigae|Auriga|latino||haedus|
Hamal|α Arietis|Aries|arabo||hamal|Traditional name (also written Hemal, Hamul, or Ras Hammel) derived from Arabic: رأس الحمل raʾs al-ḥamal ('head of the ram'), in turn from the name for the constellation as a whole, al-ḥamal ('the ram').
Hassaleh|ι Aurigae|Auriga|incerta||hassaleh|Name originating in Antonín Bečvář's 1948 star atlas, Atlas Coeli Skalnaté Pleso.
Hatysa|ι Orionis Aa|Orion|incerta|||Name originating in Antonín Bečvář's 1948 star atlas, Atlas Coeli Skalnaté Pleso.
Helvetios|51 Pegasi|Pegasus|latino|2015||Latin for 'the Helvetian' and refers to the Celtic tribe that lived in Switzerland during antiquity.
Heng|ν Centauri A|Centaurus|cinese|||From a Chinese constellation.
Heryibwia|η Sagittarii A|Sagittarius|egizio|||From the ancient Egyptian star name Hery-ib-Wia, the star in the middle of the boat, within the constellation Wia.
Heze|ζ Virginis A|Virgo|incerta||heze|Name originating in Antonín Bečvář's 1948 star atlas, Atlas Coeli Skalnaté Pleso.
Hoerikwaggo|α Mensae A|Mensa|Afrikaans|||From the Afrikaans form of Khoekhoe Huriǂoaxa, referring to Table Mountain which its constellation represents.
Hoggar|HD 28678|Taurus|algerino|2019||Algerian proposal; named after the Hoggar Mountains.
Holoea|IRAS 05327+3404|Auriga|hawaiano|||The name is Hawaiian for "flowing gas", given to a young stellar object that was discovered from Hawaii.
Homam|ζ Pegasi|Pegasus|arabo||homam|
Honores|7 Andromedae|Andromeda|latino|||From the historical constellation Honores Friderici.
Horna|HAT-P-38|Triangulum|finlandese|2019||Finnish proposal; the name of hell or the underworld in Finnic mythology.
Hru|σ Aquilae A|Aquila|balinese|||From a Balinese constellation of an arrow, corresponding to Aquila.
Huagai|ι Cassiopeiae Aa|Cassiopeia|cinese|||From the Chinese asterism Huá Gài (Canopy of the Emperor, 華蓋).
Hunahpú|HD 98219|Crater|Maya|2019||Honduran proposal; one of the Maya Hero Twins who became the Sun in K'iche' Maya mythology.
Hunor|HAT-P-2|Hercules|ungherese|2019||Hungarian proposal; named after the Hunor, one of the legendary ancestors of the nation.
Hydor|2 Ceti|Cetus|greco|||From an ancient Greek constellation (Ὕδωρ, "water"); previously applied to λ Aquarii.
Idigna|π Piscium A|Pisces|sumero|||The Sumerian name for the river Tigris, represented by an ancient constellation in this area.
Iklil|ρ Scorpii Aa|Scorpius|arabo|||
Illyrian|HD 82886|Leo Minor|albanese|2019||Albanian proposal; named after the Illyrians, the people from whom Albanians are descended and what they call themselves.
Imai|δ Crucis|Crux|Mursi||imai|Traditional Mursi name, after the imai grass that grows along the banks of the Omo River.
Inquill|HD 156411|Ara|Peruvian|2019||Peruvian proposal; a character in the story Way to the Sun by Abraham Valdelomar.
Intan|HD 20868|Fornax|malese|2019||Malaysian proposal; means 'diamond' in the Malay language.
Intercrus|41 Lyncis|Ursa Major|latino|2015||Intercrus means 'between the legs' in Latin, referring to the star's position in the constellation Ursa Major.
Irena|WASP-38|Hercules|Slovenian|2019||Slovenian proposal; a character in the novel Under the Free Sun by Fran Saleški Finžgar.
Itonda|HD 208487|Grus|Myene|2019||Gabonese proposal; means 'all that is beautiful' in the Myene language.
Izar|ε Boötis A|Boötes|arabo||izar|Originally from Arabic: إزار ʾizār ('veil') In the Calendarium of Al Achsasi Al Mouakket, it is designated منطقة ألعوع minṭaqat al‑ʿawwaʿ, translated into Latin as Cingulum Latratoris ('belt of barker').
Jabbah|ν Scorpii Aa|Scorpius|arabo|||
Jian|ξ2 Sagittarii|Sagittarius|cinese|||From the Chinese constellation Jiàn (建), meaning to set up or erect.
Jiantai|δ2 Lyrae|Lyra|cinese|||From the Chinese constellation Jiàn Tái (Clepsydra Terrace, 渐台).
Jishui|ο Geminorum|Gemini|cinese|||
Jiu|ι Pegasi Aa|Pegasus|cinese|||From the Chinese asterism Jiù (Mortar, 臼).
Jordanus|25 Canum Venaticorum A|Canes Venatici|latino|||From the historical constellation Jordanus.
Junnanmen|φ Andromedae A|Andromeda|cinese|||From the Chinese star name Jūn Nán Mén (军南门, "Southern Military Gate").
Kaewkosin|GJ 3470|Cancer|thailandese|2022||Thai proposal; named after the crystals of the Hindu deity of Indra in the Thai language.
Kaffaljidhma|γ Ceti A|Cetus|arabo||kaffaljidhma|
Kaffalmusalsala|κ Andromedae|Andromeda|arabo|||From Arabic كفّ المسلسة, "Hand of the Chained Woman ", originally an asterism of three stars.
Kalasungsang|ρ Boötis|Boötes|balinese|||From a Balinese constellation of an upside-down demon, corresponding to Boötes.
Kalausi|HD 83443|Vela|Dholuo|2019||Kenyan proposal; means a very strong whirling column of wind in the Dholuo language.
Kamelos|HD 45866|Camelopardalis|greco|||From the Greek for camel, a pun on its constellation Camelopardalis (literally "spotted camel", representing a giraffe).
Kamuy|HD 145457|Corona Borealis|Ainu|2019||Japanese proposal; a word denoting Kamuy, a supernatural entity in the Ainu language.
Kang|κ Virginis|Virgo|cinese|||From the Chinese name 亢 Kàng ('the neck').
Kapteyn's Star|VZ Pictoris|Pictor|eponimo||kapteyn|Named after the Dutch astronomer Jacobus Kapteyn.
Karaka|HD 137388|Apus|maori|2019||New Zealand proposal; word for a local plant that produces orange fruit in the Māori language.
Kaus Australis|ε Sagittarii A|Sagittarius|arabo-latino||kausaustralis|Part of the Teapot asterism.
Kaus Borealis|λ Sagittarii|Sagittarius|arabo-latino||kausborealis|The top of the Teapot asterism.
Kaus Media|δ Sagittarii A|Sagittarius|arabo-latino||kausmedia|Part of the Teapot asterism.
Kautoki|ζ1 Lyrae A|Lyra|polinesiano|||From the Kapingamarangi asterism Kautoki, the adze handle.
Kaveh|HD 175541|Serpens|persiano|2019||Iranian proposal; named after Kāve, a hero of the epic poem Shahnameh composed by Ferdowsi.
Keid|ο2 Eridani A|Eridanus|arabo||keid|
Kenemu|ρ1 Sagittarii|Sagittarius|egizio|||From the ancient Egyptian decan Kenemu.
Khambalia|λ Virginis A|Virgo|copto|||
Khepdenreret|ε Herculis Aa|Hercules|egizio|||Ancient Egyptian star name within the constellation Reret, a hippopotamus goddess.
Kitalpha|α Equulei A|Equuleus|arabo||kitalpha|
Kochab|β Ursae Minoris|Ursa Minor|arabo||kochab|
Koeia|HIP 12961|Eridanus|taíno|2019||Puerto Rican proposal; means 'star' in the Taíno language.
Koit|XO-4|Lynx|Estonian|2019||Estonian proposal; means 'dawn' in the Estonian language.
Komondor|HAT-P-12|Canes Venatici|ungherese|2022||Hungarian proposal; after the dog breed of the same name.
Kornephoros|β Herculis Aa|Hercules|greco||kornephoros|
Kosjenka|WASP-63|Columba|croato|2022||Croatian proposal; after a character from Croatian Tales of Long Ago.
Kraz|β Corvi|Corvus|incerta||kraz|Name originating in Antonín Bečvář's 1948 star atlas, Atlas Coeli Skalnaté Pleso.
Krios|HD 240429|Cassiopeia|greco|||Named after Krios, a Titan in Greek mythology.
Kronos|HD 240430|Cassiopeia|greco|||Named after Kronos, a Titan in Greek mythology.
Kuda|δ Andromedae|Andromeda|balinese|||From a Balinese constellation of a horse, corresponding to Pegasus and parts of Andromeda.
Kui|η Andromedae A|Andromeda|cinese|||From the Chinese constellation Kui (奎), the Legs.
Kulou|ι Centauri|Centaurus|cinese|||From the Chinese constellation Kulou (库楼), the Arsenal.
Kurhah|ξ Cephei Aa|Cepheus|arabo|||
La Superba|Y Canum Venaticorum|Canes Venatici|italiano|||A modern (19th century) name, due to Angelo Secchi.
Lang-Exster|α Tucanae|Tucana|Dutch-Malay|||Lang is a Malay/Indonesian word meaning hornbill, Exster a Dutch word meaning magpie; both were historically used in association with Tucana. Double name, given to the two components of a binary star system.
Larawag|ε Scorpii|Scorpius|wardaman (aborigeno)||wei|Traditional name in the culture of the Wardaman people of the Northern Territory of Australia.
Leepwal|ζ Centauri A|Centaurus|marshallese|||Traditional Marshallese name (Ļeepwal), pronounced "leyepwal".
Leidian|ρ Pegasi A|Pegasus|cinese|||From the Chinese constellation Léi Diàn (Thunder and Lightning, 雷電).
Lembu|97 Tauri|Taurus|balinese|||From a Balinese constellation of an ox, corresponding to Taurus.
Lerna|HAT-P-42|Hydra|greco|2019||Greek proposal; named after Lerna, the lake where the mythical Hydra lived.
Lesath|υ Scorpii|Scorpius|arabo||lesath|
Libertas|ξ Aquilae|Aquila|latino|2015||Latin for 'liberty' (Aquila is Latin for 'eagle', a popular symbol of liberty).
Lich|PSR B1257+12|Virgo|inglese|2015||A neutron star and pulsar with planets. A lich is a fictional undead creature known for controlling other undead creatures with magic.
Liesma|HD 118203|Ursa Major|Latvian|2019||Latvian proposal; means 'fire' and is the name of a character in the poem Staburags un Liesma.
Ligong|λ Pegasi|Pegasus|cinese|||From the Chinese constellation Ligong (離宮), a secondary palace.
Lilii Borea|39 Arietis|Aries|latino|||
Lintangkumba|τ2 Aquarii|Aquarius|Indonesian|||From Indonesian lintang 'constellation' and Kumba (Sanskrit: कुम्भ, romanized: kumbha), the Indian and Indonesian name for Aquarius.
Lionrock|HD 212771|Aquarius|inglese|2019||Hong Kong proposal; named after Lion Rock, a culturally important lion-shaped peak.
Lucilinburhuc|HD 45350|Auriga|Luxembourgish|2019||Luxembourger proposal; named after the Fortress of Luxembourg built in 963 by Count Siegfried, the founder of Luxembourg.
Lumbung|CH Crucis|Crux|balinese|||From a Balinese constellation of a rice barn, corresponding to Crux.
Lusitânia|HD 45652|Monoceros|portoghese|2019||Portuguese proposal; ancient name for Lusitania, the region where most of Portugal is situated.
Luyten's Star|GJ 273|Canis Minor|eponimo|||Named after the Dutch-American astronomer Willem Jacob Luyten.
Maasym|λ Herculis|Hercules|arabo|||
Macondo|HD 93083|Antlia|Colombian|2019||Colombian proposal; named after a mythical village from the novel Cien anos de soledad (One Hundred Years of Solitude) by Gabriel García Márquez.
Maenalus|109 Virginis|Virgo|latino|||From the historical constellation Mons Maenalus.
Mago|HD 32518|Camelopardalis|etiope|2019||German proposal; named after Mago National Park, a national park in Ethiopia noted for its giraffes (Camelopardalis is Latin for 'giraffe').
Magur|HD 168592|Corona Australis|sumero|||From the ancient Sumerian constellation MA2.GUR8, the Boat.
Mahasim|θ Aurigae A|Auriga|arabo||mahasim|
Mahsati|HD 152581|Ophiuchus|Azerbaijani|2019||Azerbaijani proposal; named after the poet Mahsati Ganjavi.
Maia|20 Tauri|Taurus|greco||maia|Member of the Pleiades open star cluster (M45). Maia was one of the Pleiades sisters in Greek mythology.
Malmok|WASP-39|Virgo|Aruban|2019||Aruban proposal; the indigenous name given to Palm Beach, a beach and popular snorkelling spot.
Marfik|λ Ophiuchi Aa|Ophiuchus|arabo||marfik|
Markab|α Pegasi|Pegasus|arabo||markab|
Markeb|κ Velorum A|Vela|arabo||markeb|
Márohu|WASP-6|Aquarius|taíno|2019||Dominican Republic proposal; the god of drought and protector of the Sun.
Marsic|κ Herculis A|Hercules|arabo|||
Maru|WD 0806−661|Volans|coreano|2022||South Korean proposal; Korean word meaning sky.
Matar|η Pegasi Aa|Pegasus|arabo||matar|
Matrichakra|δ Coronae Borealis|Corona Borealis|indiano|||From the Indian name for Corona Borealis, Mātṛcakra, The Circle (मातृचक्र).
Matza|HIP 65426|Centaurus|Zoque|2022||Mexican proposal; Zoque word for star.
Mazaalai|HAT-P-21|Ursa Major|Mongolian|2019||Mongolian proposal; a name given to the Gobi bear.
Mebsuta|ε Geminorum|Gemini|arabo||mebsuta|
Megrez|δ Ursae Majoris|Ursa Major|arabo||megrez|Member of the Big Dipper or the Plough (UK).
Meissa|λ Orionis A|Orion|arabo||meissa|Traditional name deriving from Arabic: الميسان al-maysān ('the shining one').
Mekbuda|ζ Geminorum Aa|Gemini|arabo||mekbuda|
Meleph|ε Cancri Aa|Cancer|arabo|||
Menkalinan|β Aurigae Aa|Auriga|arabo||menkalinan|
Menkar|α Ceti|Cetus|arabo||menkar|Derived from Arabic: منخر manẖar ('nostril'), or al‑minẖar ('nose' ).
Menkent|θ Centauri|Centaurus|arabo-latino||menkent|
Menkib|ξ Persei|Perseus|arabo|||
Merak|β Ursae Majoris|Ursa Major|arabo||merak|Member of the Big Dipper or the Plough (UK).
Merga|38 Boötis|Boötes|latino|||
Meridiana|α Coronae Australis|Corona Australis|latino|||
Merope|23 Tauri Aa|Taurus|greco||merope|Member of the Pleiades open star cluster (M45). Merope was one of the Pleiades sisters in Greek mythology.
Mesarthim|γ1 Arietis A|Aries|arabo||mesarthim|
Miaplacidus|β Carinae|Carina|arabo-latino||miaplacidus|
Mimosa|β Crucis|Crux|latino||mimosa|Also bore the alternative historical name "Becrux", a modern contraction of the Bayer designation.
Minchir|σ Hydrae|Hydra|arabo|||
Minelauva|δ Virginis|Virgo|arabo|||Alternately spelled Minelava.
Mintaka|δ Orionis Aa|Orion|arabo||mintaka|The right-most star in Orion's belt. The name Mintaka itself is derived from Arabic: منطقة manṭaqa ('belt').
Mira|ο Ceti A|Cetus|latino||mira|Latin for 'wonderful' or 'astonishing'; named by Johannes Hevelius in his Historiola Mirae Stellae (1662).
Mirach|β Andromedae|Andromeda|arabo||mirach|
Miram|η Persei A|Perseus|incerta|||
Mirfak|α Persei|Perseus|arabo||mirfak|
Mirzam|β Canis Majoris|Canis Major|arabo||mirzam|
Misam|κ Persei Aa|Perseus|arabo|||
Mizar|ζ Ursae Majoris Aa|Ursa Major|arabo||mizar|Member of the Big Dipper or the Plough (UK). The name is originally from Arabic: المئزر al-miʾzar ('apron, waistband, girdle'). Also called 禄 Lù ('Status'), one of the "Three Stars" in Chinese mythology. The Lù star is believed to be Zhang Xian, who lived during the Later Shu dynasty. The word lù specifically refers to the salary of a government official. As such, the Lù star is the star of prosperity, rank, and influence.
Moldoveanu|XO-1|Corona Borealis|rumeno|2019||Romanian proposal; named after Moldoveanu Peak, the highest peak in Romania.
Mönch|HD 130322|Virgo|svizzero|2019||Swiss proposal; named after Mönch, a prominent Alpine peak in Switzerland.
Montuno|WASP-79|Eridanus|Panamanian|2019||Panamanian proposal; a traditional dancing costume.
Morava|WASP-60|Pegasus|serbo|2019||Serbian proposal; named after the Great Morava river system.
Moriah|HAT-P-23|Delphinus|arabo|2019||Palestinian proposal; ancient name for Temple Mount in Jerusalem.
Moth|HD 61005|Puppis|inglese|||This star is surrounded by a debris disk that resembles a moth.
Mothallah|α Trianguli A|Triangulum|arabo||mothallah|
Mouhoun|HD 30856|Eridanus|Burkinabè|2019||Burkina Faso proposal; named after the Black Volta, the largest river.
Mpingo|WASP-71|Cetus|Tanzanian|2019||Tanzanian proposal; named after Dalbergia melanoxylon, a tree whose ebony wood is used for musical instruments.
Muliphein|γ Canis Majoris|Canis Major|arabo|||
Muning|γ Serpentis Aa|Serpens|wardaman (aborigeno)|||"Small rock cod"; a traditional Wardaman name for β & γ Serpentis.
Muphrid|η Boötis Aa|Boötes|arabo||muphrid|Alternative traditional spelling of Mufrid.
Muscida|ο Ursae Majoris A|Ursa Major|latino|||
Musica|18 Delphini|Delphinus|greco|2015||Latin for 'music' (the ancient Greek musician Arion's life was saved at sea by dolphins (delphinus) after attracting their attention by playing his kithara).
Muspelheim|HAT-P-29|Perseus|norreno|2019||Danish proposal; named after the Norse mythological realm of fire Muspelheim.
Naga|γ Hydrae A|Hydra|indiano|||From a Balinese constellation of a serpent or large snake corresponding to Hydra.
Nahn|ξ Cancri A|Cancer|arabo|||
Naledi|WASP-62|Dorado|sudafricano|2019||South African proposal; means 'star' in the Sesotho, SeTswana and SePedi languages.
Nandou|φ Sagittarii A|Sagittarius|cinese|||From the Chinese constellation Nándŏu (Southern Dipper, 南斗), one of the lunar mansions.
Naos|ζ Puppis|Puppis|greco||naos|
Nashira|γ Capricorni A|Capricornus|arabo||nashira|
Násti|HD 68988|Ursa Major|uralico|2019||Norwegian proposal; means 'star' in the Sámi language.
Natasha|HD 85390|Vela|Zambian|2019||Zambian proposal; means 'thank you' in many national languages.
Necklace|IRAS 19417+1701|Sagitta|inglese|||Central star of a planetary nebula with a knotted ring structure, resembling a necklace.
Neichu|π2 Pegasi|Pegasus|cinese|||From the Chinese asterism Nèichŭ (Inner Pestle, 內杵).
Nekkar|β Boötis|Boötes|arabo||nekkar|
Nembus|51 Andromedae|Andromeda|latino|||
Nenque|HD 6434|Phoenix|Waorani|2019||Ecuadorian proposal; means 'the Sun' in the language of the Waorani tribes.
Nervia|HD 49674|Auriga|celtico|2019||Belgian proposal; adapted from Nervii, a Celtic tribe.
Nganurganity|σ Canis Majoris|Canis Major|Wergaia|||Traditional name from the Boorong people of northwestern Victoria, Australia, referring to the jacky lizard. Also historically written Unurgunite. [ˈŋanuɾˌɡ̊aniɟ̊]
Niandao|R Lyrae|Lyra|cinese|||From the Chinese asterism Niăn Dào (Imperial Passageway, 辇道).
Nihal|β Leporis A|Lepus|arabo||nihal|
Nikawiy|HD 136418|Boötes|Cree|2019||Canadian proposal; means 'mother' in the Cree language.
Ninnisig|θ Lyrae|Lyra|sumero|||An ancient Sumerian name, representing the goddess Ninnisig.
Noquisi|GJ 436|Leo|Cherokee|2022||United States proposal; Cherokee word for star.
Nosaxa|HD 48265|Puppis|Moqoit|2019||Argentinian proposal; means 'spring' in the Moqoit language.
Nüchuang|π Herculis|Hercules|cinese|||From the Chinese constellation Nǚ Chuáng (Woman's Bed, 女床).
Nunki|σ Sagittarii Aa|Sagittarius|sumero||nunki|Along with τ Sagittarii, it makes up the handle of the Teapot asterism.
Nusakan|β Coronae Borealis A|Corona Borealis|arabo|||
Nushagak|HD 17156|Cassiopeia|americano|2019||American proposal; named after the Nushagak River in Alaska.
Nyamien|WASP-15|Centaurus|Akan|2019||Ivory Coast proposal; named after the supreme creator deity of Akan religion.
Ogma|HD 149026|Hercules|celtico|2015||Named after Ogma, a deity in Celtic mythology.
Okab|ζ Aquilae A|Aquila|arabo|||
Orkaria|GJ 1214|Ophiuchus|Maasai|2022||Kenyan proposal; Maa word for red ochre.
Pabilsang|ν2 Sagittarii A|Sagittarius|sumero|||From the ancient Sumerian name of Sagittarius, Pabilsaĝ.
Pagru|η Aquilae Aa|Aquila|accadico|||From the Babylonian constellation "the Dead Man" recorded in MUL.APIN.
Paikauhale|τ Scorpii|Scorpius|hawaiano|||Traditional Hawaiian name.
Paloma|2MASS J05243042+4244506|Auriga|spagnolo|||Named after the Spanish word for dove or pigeon, in reference to the shape of a nearby supernova remnant.
Paradys|α Apodis|Apus|olandese|||From Paradys-vogel, a historical Dutch name of Apus.
Parumleo|WASP-32|Pisces|latino|2019||Singaporean proposal; the name is Latin for 'little lion'.
Paushna|ζ Piscium Ba|Pisces|indiano|||Pauṣṇa (पौष्ण), another name for the 27th nakshatra Revati.
Peacock|α Pavonis A|Pavo|inglese||peacock|Designated "Peacock" (after the constellation) by His Majesty's Nautical Almanac Office for the Royal Air Force in the 1930s.
Peony Star|WR 102ka|Sagittarius|inglese|||Named after its surrounding nebula, which resembles a peony flower.
Petra|WASP-80|Aquila|Jordanian|2019||Jordanian proposal; Named after Petra, the archaeological city and UNESCO World Heritage Site.
Phact|α Columbae|Columba|arabo||phact|
Phecda|γ Ursae Majoris|Ursa Major|arabo||phecda|A member of the Big Dipper or the Plough (UK). Alternative traditional names are Phekda or Phad.
Pherkad|γ Ursae Minoris|Ursa Minor|arabo||pherkad|From Arabic al-farqadan "the two calves" for β and γ Ursae Minoris.
Pherkad Minor|11 Ursae Minoris|Ursa Minor|arabo|||A fainter neighbor of Pherkad; the name originates with Piazzi.
Phoenicia|HD 192263|Aquila|Phoenician|2019||Lebanese proposal; named after Phoenicia, the ancient civilisation.
Phyllon Kissinou|23 Comae Berenices|Coma Berenices|greco|||From its description in the Almagest (φύλλοv κισσίνου, an ivy leaf).
Piautos|λ Cancri A|Cancer|copto|||
Pili|ω Piscium|Pisces|cinese|||From the Chinese constellation Pī Lì (Thunderbolt, 霹靂).
Pincoya|HD 164604|Sagittarius|cileno|2019||Chilean proposal; named after Pincoya, a female water spirit from local mythology.
Ping|ε Leporis|Lepus|cinese|||From the Chinese asterism Ping (屏, representing a screen in front of a toilet.
Pipirima|μ2 Scorpii A|Scorpius|Tahitian|||
Pipit|ν Puppis|Puppis|Kendayan|||Traditional name from the Kendayan people of West Kalimantan province, Indonesia.
Pipoltr|TrES-3|Hercules|tedesco|2019||Liechtenstein proposal; named after a bright and visible butterfly in the local dialect of Triesenberg.
Pistol Star|V4647 Sagittarii|Sagittarius|inglese|||Named by its discoverers after the surrounding Pistol Nebula.
Plaskett's Star|V640 Monocerotis|Monoceros|eponimo|||Named after the Canadian astronomer John Stanley Plaskett.
Pleione|28 Tauri Aa|Taurus|greco||pleione|Member of the Pleiades open star cluster (M45). Pleione was the mother of the Pleiades sisters in Greek mythology.
Poerava|HD 221287|Tucana|maori|2019||Cook Islands proposal; means a large mystical black pearl in the Cook Islands Māori language.
Polaris|α Ursae Minoris Aa|Ursa Minor|latino||polaris|Became known as stella polaris ('polar star') during the Renaissance.See polar star for other names based on its position close to the celestial pole.
Polaris Australis|σ Octantis|Octans|latino||polarisaustralis|See South Star.
Polis|μ Sagittarii Aa|Sagittarius|greco|||
Pollux|β Geminorum|Gemini|greco||pollux|
Pongaponga|ε1 Lyrae A|Lyra|Cook Islands|||Traditional name from Pukapuka for the double star ε Lyrae, meaning "the nostrils of the rat".
Porrima|γ Virginis A|Virgo|latino||porrima|
Praecipua|46 Leonis Minoris|Leo Minor|latino|||
Prima Hyadum|γ Tauri A|Taurus|latino||hyadum1|
Procyon|α Canis Minoris A|Canis Minor|greco||procyon|Ancient Greek: προκύον prokuon ('preceding the Dog') (viz. Sirius); Latinized as Antecanis.
Propus|η Geminorum A|Gemini|greco||propus|
Protome|6 Equulei|Equuleus|greco|||Protome, the Bust, was the ancient Greek name of Equuleus.
Proxima Centauri|α Centauri C|Centaurus|latino||proxima|The nearest star to the Sun.
Przybylski's Star|V816 Centauri|Centaurus|eponimo|||Named after the Polish-Australian astronomer Antoni Przybylski.
Pulcherrima|ε Boötis B|Boötes|latino||izar|Named Pulcherrima ('most beautiful') by Friedrich Georg Wilhelm von Struve.
Puwuh Atarung|ι Piscium|Pisces|balinese|||From a Balinese constellation of battling quails, corresponding to Pisces.
Qedty|δ Coronae Australis|Corona Australis|egizio|||From the ancient Egyptian constellation Qedty (ḳdty), the Two Nets.
Qigong|δ Boötis A|Boötes|cinese|||From the Chinese asterism Qī Gōng (Seven Excellencies, 七公).
Quadrans|44 Boötis A|Boötes|latino|||From the historical constellation Quadrans Muralis.
Ramus|102 Herculis|Hercules|latino|||From the historical constellation Ramus Pomifer (Cerberus et Ramus).
Ran|ε Eridani|Eridanus|norreno|2015|ran|Named after Rán, the Norse goddess of the sea.
Rana|δ Eridani|Eridanus|latino|||Rana is Latin for 'frog'.
Rangifer|49 Cassiopeiae A|Cassiopeia|latino|||From the historical constellation Rangifer (or Tarandus).
Rapeto|HD 153950|Scorpius|Malagasy|2019||Malagasy proposal; the name of a giant creature from folklore.
Rasalas|μ Leonis|Leo|arabo||rasalas|
Rasalgethi|α1 Herculis Aa|Hercules|arabo||rasalgethi|Also spelled Ras Algethi.
Rasalhague|α Ophiuchi A|Ophiuchus|arabo||rasalhague|Also spelled Ras Alhague.
Rasalnaqa|ι Andromedae|Andromeda|arabo|||From an Arabic asterism of three stars, "The Head of the She-Camel".
Rastaban|β Draconis A|Draco|arabo||rastaban|
Red Rectangle|HD 44179|Monoceros|inglese|||The star is surrounded by a nebula; the name describes its appearance.
Regor|γ Velorum|Vela|americano||regor|Named in honor of NASA astronaut Roger Chaffee, who died in the Apollo 1 fire: Regor is Roger spelled backwards. Also known as Suhail and Suhail al Muhlif, which also apply to λ Velorum (Suhail).
Regulus|α Leonis A|Leo|latino||regulus|Latin for 'prince' or 'little king'. Regulus was known to Persian astrologers as "Venant, Watcher of the North", one of the royal stars.
Revati|ζ Piscium Aa|Pisces|indiano||revati|Revatī (रेवती), the 27th nakshatra in Indian astronomy, also the name of a Hindu goddess.
Rhombus|α Reticuli A|Reticulum|greco|||From a historical name for Reticulum.
Rigel|β Orionis A|Orion|arabo||rigel|Traditional name first recorded in the Alfonsine Tables of 1252 and derived from the Arabic name الرجل الجوزاء اليسرى ar-rijl al-jawzāʾ al-yasrá ('the left leg (foot) of Jauzah'[definition needed]) (rijl meaning 'leg, foot').
Rigil Kentaurus|α Centauri A|Centaurus|arabo||rigilkentaurus|The name is originally from Arabic: رجل قنطورس rijl qantūris ('foot of the centaur').
Rosalíadecastro|HD 149143|Ophiuchus|spagnolo|2019||Spanish proposal; named after the writer Rosalía de Castro.
Rosette Eye|RAFGL 961|Monoceros|inglese|||A star in the Rosette Nebula with surrounding dust that resembles a cat's eye.
Rotanev|β Delphini A|Delphinus|latino||rotanev|The name appeared in Piazzi's Palermo Star Catalogue in 1814, added by Niccolò Cacciatore as a prank along with Sualocin (α Delphini); "Rotanev" is Venator, the Latin form of Italian: Cacciatore ('hunter'), spelt backwards.
Ruchbah|δ Cassiopeiae Aa|Cassiopeia|arabo||ruchbah|Derived from Arabic: ركبة rukba ('knee'). The alternative historical name Ksora appeared in a 1951 publication, Atlas Coeli (Skalnate Pleso Atlas of the Heavens) by Czech astronomer Antonín Bečvář; professor Paul Kunitzch has been unable to find any clues as to the origin of the name.
Rukbat|α Sagittarii|Sagittarius|arabo||rukbat|
Sabik|η Ophiuchi A|Ophiuchus|arabo||sabik|
Saclateni|ζ Aurigae A|Auriga|arabo|||
Sadachbia|γ Aquarii Aa|Aquarius|arabo||sadachbia|
Sadalbari|μ Pegasi|Pegasus|arabo||sadalbari|
Sadalmelik|α Aquarii|Aquarius|arabo||sadalmelik|
Sadalsuud|β Aquarii A|Aquarius|arabo||sadalsuud|
Sadr|γ Cygni|Cygnus|arabo||sadr|
Safina|88 Aquarii|Aquarius|arabo|||From an Arabic constellation, the Ship.
Sagarmatha|HD 100777|Leo|Nepali|2019||Nepalese proposal; the Nepali name for the world's highest peak (Mount Everest).
Saiph|κ Orionis|Orion|arabo||saiph|Traditional name from Arabic: سیف الجبار sayf al-jabbār, literally 'saif ('sword') of the giant'.
Salm|τ Pegasi|Pegasus|arabo|||
Sāmaya|HD 205739|Piscis Austrinus|Sri Lankan|2019||Sri Lankan proposal; means 'peace' in the Sinhala language.
Sansuna|HAT-P-34|Sagitta|maltese|2019||Maltese proposal; a mythological giant from Maltese folk tales.
Sapaki|WR 67a|Circinus|quechua|||Quechua word for 'solitary', so named as this star is thought to have formed in isolation.
Sargas|θ Scorpii A|Scorpius|sumero||sargas|
Sarin|δ Herculis Aa|Hercules|incerta|||Name originating in Antonín Bečvář's 1948 star atlas, Atlas Coeli Skalnaté Pleso.
Sarvvis|δ Persei A|Perseus|uralico|||From the Sámi constellation Sarvvis, the (male) reindeer or moose.
Sceptrum|53 Eridani A|Eridanus|latino|||Formerly "p Sceptri" in the constellation of Sceptrum Brandenburgicum.
Scheat|β Pegasi|Pegasus|arabo||scheat|
Schedar|α Cassiopeiae|Cassiopeia|arabo||schedar|Also traditionally written Schedir; both originally from Arabic: صدر ṣadr ('breast'); also called الضاة الكرسي aḍ-ḍāh al-kursiyy ('the lady in the chair' by Ulugh Beg, written as Dath Elkarti by Giovanni Battista Riccioli in 1651).
Secunda Hyadum|δ1 Tauri Aa|Taurus|latino|||
Segin|ε Cassiopeiae|Cassiopeia|incerta||segin|From an erroneous transcription of Seginus, the traditional name for γ Boötis.
Seginus|γ Boötis Aa|Boötes|arabo||seginus|A mistranscription of the Arabic form of Boötes.
Shakata|75 Tauri|Taurus|indiano|||From the Indian name for the Hyades, Rohiṇīśakaṭa (रोहिणीशकट), the cart of Rohini.
Shakh|β Sagittae|Sagitta|sumero|||From the Sumerian constellation ŠAḪ, the Pig.
Sham|α Sagittae|Sagitta|arabo||sham|From Arabic al-sahm, the arrow.
Shama|HD 99109|Leo|Urdu|2019||Pakistani proposal; an Urdu literary term meaning 'a small lamp or flame'.
Shangcheng|HD 19275|Cassiopeia|cinese|||From the Chinese star name Shàng Chéng (The Great Imperial Minister, 上丞).
Shangwei|HD 42818 A|Camelopardalis|cinese|||From the Chinese star name Shàng Wèi (The Great Imperial Guard, 上衛).
Shaomin|ρ Leonis|Leo|cinese|||Chinese star name, Shaomin (少民).
Shaowei|γ Camelopardalis A|Camelopardalis|cinese|||From the Chinese star name Shào Wèi (The Second Imperial Guard, 少衛).
Sharjah|HIP 79431|Scorpius|Emirati|2019||United Arab Emirates proposal; named after Sharjah, the cultural capital and city of knowledge of the UAE.
Shatabhisha|λ Aquarii|Aquarius|indiano|||Śatabhiṣa (शतभिष), "hundred physicians", the 24th nakshatra in Indian astronomy.
Shaula|λ Scorpii Aa|Scorpius|arabo||shaula|
Sheliak|β Lyrae Aa1|Lyra|arabo||sheliak|
Shengong|HD 153072 A|Scorpius|cinese|||From the Chinese star name Shengong (神宫, Divine Palace).
Sheratan|β Arietis A|Aries|arabo||sheratan|
Shimu|ζ Andromedae A|Andromeda|cinese|||From the Chinese star name Tian Shi Mu, The Eye of the Celestial Pig.
Sika|HD 181720|Sagittarius|Ewe|2019||Ghanaian proposal; means 'gold' in the Ewe language.
Simmakh|41 Piscium|Pisces|sumero|||From SIM.MAḪ, the swallow, an ancient Mesopotamian constellation in the area of Pisces.
Sirius|α Canis Majoris A|Canis Major|greco||sirius|Ancient Greek: Σείριος 'the scorcher'; in Egyptian Sopdet, rendered in Greek as Σῶθις Sōthis. As the brightest star in the sky, Sirius has proper names in numerous cultures, including Polynesian (Māori: Takurua; Hawaiian: Ka'ulua ('Queen of Heaven'), among others). Also known as the "Dog Star".
Situla|κ Aquarii A|Aquarius|latino||situla|
Siwarha|α Orionis B|Orion|arabo|||"Her Bracelet" in Arabic, proposed by the discovery team.
Skat|δ Aquarii A|Aquarius|arabo||skat|
Solaris|BD+14 4559|Pegasus|latino|2019||Polish proposal; named after Solaris, a novel by Stanisław Lem.
Solitaire|58 Hydrae|Hydra|latino|||From the historical constellation Turdus Solitarius.
Southern Crab|WRAY 16-147|Centaurus|inglese|||The star is surrounded by a nebula that resembles the Crab Nebula.
Speedy Mic|BO Microscopii|Microscopium|inglese|||Named in reference to its very rapid rotation.
Spica|α Virginis Aa|Virgo|arabo||spica|Other traditional names are Azimech, from Arabic: السماك الأعزل as-simāk al-ʾaʿzal ('the undefended') and Alarph, Arabic for 'the grape gatherer'. Known in Indian astronomy as Chitra ('the bright one').
Stella Ludoviciana|HD 116798|Ursa Major|latino|||Named by Johann Georg Liebknecht after Louis V, Landgrave of Hesse-Darmstadt.
Stellio|α Lacertae|Lacerta|latino|||From a historical name for Lacerta, referring to the stellion.
Stephanos|π Coronae Borealis|Corona Borealis|greco|||From the ancient Greek name of Corona Borealis (Στέφανος, wreath).
Sterrennacht|HAT-P-6|Andromeda|olandese|2019||Dutch proposal; named after The Starry Night by Vincent van Gogh.
Stribor|HD 75898|Lynx|Slavic|2019||Croatian proposal; named after Stribog, the god of winds in Slavic mythology. Stribor is also a character in the book Priče iz davnine (Croatian Tales of Long Ago) by Ivana Brlić-Mažuranić.
Sualocin|α Delphini Aa|Delphinus|latino||sualocin|The name appeared in Piazzi's Palermo Star Catalogue in 1814, added by Niccolò Cacciatore as a prank along with Rotanev (β Delphini); "Sualocin" is Nicolaus, the Latin form of Italian: Niccolò ('Nicholas'), spelt backwards.
Subra|ο Leonis Aa|Leo|arabo||subra|
Suhail|λ Velorum|Vela|arabo||suhail|Traditionally, this name also applied to γ Velorum (Regor).
Sukhurmashu|α1 Capricorni A|Capricornus|accadico|||From the Akkadian name of Capricornus.
Sulafat|γ Lyrae|Lyra|arabo||sulafat|
Syrma|ι Virginis|Virgo|greco|||
Tabit|π3 Orionis|Orion|arabo||tabit|
Taika|HAT-P-40|Lacerta|Lithuanian|2019||Lithuanian proposal; means 'peace' in the Lithuanian language.
Taiyangshou|χ Ursae Majoris|Ursa Major|cinese|||From the Chinese name 太陽守 Tàiyángshǒu ('guard of the Sun').
Taiyi|8 Draconis|Draco|cinese|||From the Chinese name 太乙 Tàiyǐ or 太一 Tàiyī ('the great one'), both of which refer to Tao.
Talitha|ι Ursae Majoris Aa|Ursa Major|arabo||talitha|Also called Talitha Borealis, as Talitha originally referred to κ Ursae Majoris (Alkaphrah) and ι Ursae Majoris together.[citation needed]
Tangra|WASP-21|Pegasus|bulgaro|2019||Bulgarian proposal; named after Tengri, the god early Bulgars worshiped.
Tania Australis|μ Ursae Majoris A|Ursa Major|arabo-latino||taniaaustralis|
Tania Borealis|λ Ursae Majoris|Ursa Major|arabo-latino||taniaborealis|
Tapecue|HD 63765|Carina|Guarani|2019||Bolivian proposal; means 'Milky Way' in Guarani.
Tarandus|2 Ursae Minoris|Cepheus|latino|||From the historical constellation Rangifer (or Tarandus).
Tarazed|γ Aquilae|Aquila|persiano||tarazed|Alternative traditional spelling of Tarazet.
Tarf|β Cancri A|Cancer|arabo||altarf|
Taygeta|19 Tauri Aa|Taurus|greco||taygeta|Member of the Pleiades open star cluster (M45). Taygete was one of the Pleiades sisters in Greek mythology.
Teegarden's Star|LSPM J0253+1652|Aries|eponimo|||Named after the American astronomer Bonnard J. Teegarden.
Tegmine|ζ1 Cancri A|Cancer|Latine|||Alternative traditional name of Tegmen.
Tejat|μ Geminorum|Gemini|arabo|||Traditional name, also called Tejat Posterior.
Telum|γ Sagittae|Sagitta|latino|||From a historical name for Sagitta, meaning "dart" in Latin.
Tengshe|V424 Lacertae|Lacerta|cinese|||From the Chinese constellation Téng Shé (螣蛇, Flying Serpent).
Tepennekhet|δ Equulei A|Equuleus|egizio|||From the ancient Egyptian star name Tepennekhet, the Head of the Giant, within the constellation Nekhet.
Tepiamenit|τ Boötis A|Boötes|egizio|||From the ancient Egyptian asterism Tepiamenit, the Predecessor of the Pole.
Terebellum|ω Sagittarii A|Sagittarius|greco|||From Ptolemy's τετράπλευρον tetrapleuron ('quadrilateral'), a group of four stars of which ω Sagittarii is the brightest.
Tevel|HAT-P-9|Auriga|ebraico|2019||Israeli proposal; means 'world' or 'universe' in the Hebrew language.
Theemin|υ2 Eridani|Eridanus|arabo|||Also written as Theemim or Beemin.
Thuban|α Draconis A|Draco|arabo||thuban|
Tiaki|β Gruis|Grus|polinesiano||tiaki|Traditional name from Tuamotu.
Tianbang|ι Herculis A|Hercules|cinese|||From the Chinese asterism Tiān Bàng (Celestial Flail, 天棓).
Tianbian|α Scuti|Scutum|cinese|||From the Chinese asterism Tiān Biàn (Market Officer, 天弁).
Tiancang|θ Ceti|Cetus|cinese|||From the Chinese asterism Tiān Cāng (天倉, Square Celestial Granary).
Tianfu|τ Aquilae|Aquila|cinese|||From the Chinese constellation Tianfu (天桴).
Tiangang|β Piscis Austrini|Piscis Austrinus|cinese|||From the Chinese single-star asterism Tiān Gāng (天綱, Celestial Rope).
Tianguan|ζ Tauri A|Taurus|cinese||tianguan|In Chinese, 天關 Tiānguān ('celestial gate'). Also reported as Akkadian: Shurnarkabti-sha-shūtū ('the star in the bull towards the south' or 'the southern star towards the chariot').
Tianhun|20 Ceti|Cetus|cinese|||From the Chinese asterism Tiān Hùn (天溷), Celestial Pigsty.
Tianji|ζ Herculis A|Hercules|cinese|||From the Chinese constellation Tiān Jì (Celestial Discipline, 天紀).
Tianjinnan|ζ Cygni A|Cygnus|cinese|||From the Chinese constellation Tianjin (天津, "Celestial Ferry"); the southern star (nan).
Tianjiu|22 Andromedae|Andromeda|cinese|||From the Chinese constellation Tiān Jiù (天厩, Celestial Stable).
Tiansi|γ Cassiopeiae Aa|Cassiopeia|cinese||navi|From the Chinese asterism Tiān Sì (Heavenly Quadriga, 天駟). It has also been called "Navi", after Gus Grissom (his middle name "Ivan" spelled backward).
Tianyi|7 Draconis|Draco|cinese|||From the Chinese name 天乙 Tiānyǐ or 天一 Tiānyī ('the Celestial Great One'), a deity in Taoism.
Tianyue|4 Sagittarii A|Sagittarius|cinese|||From the Chinese constellation Tiān Yuè (天籥, Celestial Keyhole).
Timir|HD 148427|Ophiuchus|indiano|2019||Bangladeshi proposal; means 'darkness' in the Bengali language.
Tislit|WASP-161|Puppis|Amazigh|2019||Moroccan proposal; named after Tislit Lake and means 'the bride' in the Amazigh language. Associated with a heartbroken girl in legend.
Titawin|υ Andromedae A|Andromeda|marocchino|2015||Named after the settlement in northern Morocco and UNESCO World Heritage Site now known as the medina (old town) of Tétouan.
Tojil|WASP-22|Eridanus|maya|2019||Guatemalan proposal; the Tohil (patron deity) of the K'iche' Maya.
Toliman|α Centauri B|Centaurus|arabo||rigilkentaurus|The name is originally from Arabic: ظليمان ẓalīmān ('two (male) ostriches').
Tonatiuh|HD 104985|Camelopardalis|Aztec|2015||Named after Tonatiuh, the Aztec god of the Sun.
Tonglingxing|HD 49878|Camelopardalis|cinese|||From the Chinese star name Tóng Líng (Phoenix Tree Mound, 桐陵), plus xing meaning star.
Torcular|ο Piscium A|Pisces|latino|||
Triminus|ι Trianguli Aa|Triangulum|latino|||From the historical constellation Triangulum Minus.
Tugongli|ξ Pegasi A|Pegasus|cinese|||From the Chinese asterism Tŭ Gōng Lì (Clerks of the Earth Official, 土公吏).
Tuiren|HAT-P-36|Canes Venatici|irlandese|2019||Irish proposal. The aunt of the warrior Fionn mac Cumhaill of Irish legend.
Tupã|HD 108147|Crux|Gurani|2019||Paraguayan proposal; Tupã is the name of God in the Guarani language.
Tupi|HD 23079|Reticulum|Tupi|2019||Brazilian proposal; named after the indigenous Tupi people.
Tureis|ρ Puppis|Puppis|arabo|||
Tusizuo|109 Herculis|Hercules|cinese|||From the Chinese asterism Tú Sì (屠肆, "Butcher's Shop"); the left star (zuo).
Udang|θ Capricorni A|Capricornus|balinese|||From a Balinese constellation of a shrimp, corresponding to Capricornus.
Udkadua|λ Andromedae A|Andromeda|sumero|||From the ancient Sumerian constellation UD.KA.DU8.A, "the storm demon with the gaping mouth".
Ukdah|ι Hydrae|Hydra|arabo|||
Uklun|HD 102117|Centaurus|Pitkern|2019||Pitcairn Islands proposal. Aklen means 'we/us' in the Pitkern language.
Uñallamacha|HD 155985|Scorpius|quechua|||From the Incan dark constellation Uñallamacha, the cria (baby llama).
Unukalhai|α Serpentis|Serpens|arabo||unukalhai|From Arabic: عنق الحية ʿunuq al-ḥayya ('the serpent's neck'), called Cor Serpentis ('Heart of the Serpent') in Latin.
Uridim|α Lupi|Lupus|sumero|||From the ancient Sumerian constellation UR.IDIM, corresponding to Lupus.
Urquchillay|ζ2 Lyrae|Lyra|quechua|||From the Incan constellation Urquchillay, llama god of animals.
Uruk|HD 231701|Sagitta|sumero|2019||Iraqi proposal; named after Uruk, an ancient city of Sumer and Babylonia in Mesopotamia.
Uúba|LTT 9779|Sculptor|U'wa|2022||Colombian proposal; U'wa word referring to stars, seeds, or eyes.
Van Maanen's Star|Wolf 28|Pisces|eponimo|||Named after the Dutch-American astronomer Adriaan van Maanen.
Vega|α Lyrae|Lyra|arabo||vega|The name is originally from Arabic: النسر الواقع an-nasr al-wāqiʿ ('the alighting vulture') also translated as vulture cadens ('falling vulture') (see also Aetos Dios, Stymphalian birds). As the second brightest star in the northern sky, Vega has names in numerous cultures. In Chinese, it is known as 織女 ('weaving girl') from the Qi Xi love story. Vega is one of the vertices of the Summer Triangle asterism.
Veritate|14 Andromedae|Andromeda|latino|2015||Latin for 'where there is truth'.
Vindemiatrix|ε Virginis|Virgo|latino||vindemiatrix|Vindemiatrix is Latin for '(female) grape gatherer'.
Waiping|δ Piscium|Pisces|cinese|||From the Chinese asterism Wài Píng (外屏, Outer Fence).
Wasat|δ Geminorum Aa|Gemini|arabo||wasat|
Wattle|WASP-19|Vela|Australian|2022||Australian proposal; named after Acacia pycnantha, the national flower of Australia.
Wazn|β Columbae|Columba|arabo||wazn|
Weixiu|35 Arietis|Aries|cinese|||From the Chinese constellation Wèi Xiù (胃宿, Stomach), one of the lunar mansions.
Wezen|δ Canis Majoris|Canis Major|arabo||wezen|
Wouri|WASP-69|Aquarius|Cameroonian|2022||Cameroonian proposal; named after the river of the same name.
Wurren|ζ Phoenicis Aa|Phoenix|wardaman (aborigeno)|||A traditional name in the culture of the Wardaman people of the Northern Territory of Australia.
Xami|α Circini|Circinus|sudafricano|||From the South African asterism xami di mura, "Eyes of the Lion", referring to α & β Centauri; the creature's face includes α Circini.
Xamidimura|μ1 Scorpii Aa|Scorpius|sudafricano|||From the South African asterism xami di mura, "Eyes of the Lion", referring to μ1 & μ2 Scorpii (or alternatively α & β Centauri).
Xihe|HD 173416|Lyra|cinese|2019||Chinese proposal; Xihe is the goddess of the Sun in Chinese mythology. The star also represents the earliest Chinese astronomers and makers of calendars.
Xuange|λ Boötis|Boötes|cinese|||From the Chinese name 玄戈 Xuángē ('sombre lance').
Yaqana|ε Normae|Norma|quechua|||From the Incan dark constellation Yaqana, the llama.
Yed Posterior|ε Ophiuchi|Ophiuchus|arabo-latino||yedposterior|
Yed Prior|δ Ophiuchi|Ophiuchus|arabo-latino||yedprior|
Yildun|δ Ursae Minoris|Ursa Minor|turcico||yildun|From yildiz, Turkish for 'star'.
Yunü|31 Leonis A|Leo|cinese|||Chinese star name, Yunü (御女).
Yunyu|γ Piscium|Pisces|cinese|||From the Chinese asterism Yún Yǔ (Cloud and Rain, 雲雨).
Yuyu|ι Cancri A|Cancer|balinese|||From a Balinese constellation of a crab, corresponding to Cancer.
Zaniah|η Virginis Aa|Virgo|arabo||zaniah|
Zaurak|γ Eridani|Eridanus|arabo||zaurak|Traditional name, alternatively spelled Zaurac; originally from Arabic: زورق zawraq ('boat').
Zavijava|β Virginis|Virgo|arabo||zavijava|
Zembra|HATS-72|Aquarius|tunisino|2022||Tunisian proposal; named after the island of the same name.
Zhang|υ1 Hydrae|Hydra|cinese|||From the Chinese name 張 Zhāng ('extended net').
Zhou|β Serpentis A|Serpens|cinese|||Chinese star name.
Zibal|ζ Eridani Aa|Eridanus|arabo|||
Zibbatu|112 Piscium|Pisces|accadico|||Akkadian for "tails", an asterism in the Mesopotamian constellation of the swallow (SIM.MAḪ).
Zosma|δ Leonis|Leo|greco||zosma|
Zubenelgenubi|α2 Librae Aa|Libra|arabo||zubenelgenubi|
Zubenelhakrabi|γ Librae A|Libra|arabo||zubenelhakrabi|
Zubeneschamali|β Librae|Libra|arabo||zubeneschamali|
Zuogeng|η Arietis|Aries|cinese|||From the Chinese asterism Zuǒ Gēng (左更, Official in Charge of the Forest).
Zuoqi|δ Sagittae A|Sagitta|cinese|||From the Chinese asterism Zuŏ Qí (Left Flag, 左旗).
"""#
}
