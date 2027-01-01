/// Well-known areas of a city in `countries.dart`, sorted by name.
///
/// The lists are not complete, so people can always type another area. Cities
/// without a list return an empty one.
List<String> areasOf(String countryCode, String city) =>
    countryCode == 'IN' ? _indianAreas[city] ?? const [] : const [];

/// The cities that have a list, for checking them in tests.
Iterable<String> get indianCitiesWithAreas => _indianAreas.keys;

final Map<String, List<String>> _indianAreas = {
  for (final line in _areaTable.trim().split('\n'))
    if (line.trim().split('|') case [final city, final areas])
      city: areas.split(';')
        ..sort((a, b) => _sortKey(a).compareTo(_sortKey(b))),
};

/// Puts Sector 7 before Sector 10.
String _sortKey(String area) => area.toLowerCase().replaceAllMapped(
      RegExp(r'\d+'),
      (number) => number[0]!.padLeft(4, '0'),
    );

// city|area;area;...
const _areaTable = '''
Agra|Balkeshwar;Belanganj;Bodla;Civil Lines;Dayalbagh;Fatehabad Road;Idgah;Kamla Nagar;Khandari;Lohamandi;Pratap Nagar;Raja Ki Mandi;Sadar Bazaar;Shahganj;Shamshabad Road;Sikandra;Sanjay Place;Tajganj;Trans Yamuna Colony;Vijay Nagar
Ahmedabad|Ambawadi;Bapunagar;Bodakdev;Bopal;Chandkheda;Ellisbridge;Ghatlodia;Gota;Gurukul;Isanpur;Jodhpur;Maninagar;Memnagar;Motera;Naranpura;Naroda;Navrangpura;Nikol;Paldi;Prahlad Nagar;Ranip;Sabarmati;Satellite;Shahibaug;Thaltej;Vasna;Vastrapur;Vastral;Vejalpur
Amritsar|Basant Avenue;Batala Road;Chheharta;Fatehgarh Churian Road;Golden Avenue;Green Avenue;Hall Bazaar;Islamabad;Lawrence Road;Maqbool Pura;Majitha Road;Putlighar;Ranjit Avenue;Sultanwind;Tarn Taran Road;Verka;White Avenue
Bengaluru|Banashankari;Basavanagudi;Bellandur;BTM Layout;Electronic City;Frazer Town;Hebbal;HSR Layout;Indiranagar;Jayanagar;JP Nagar;Kalyan Nagar;Kengeri;Koramangala;KR Puram;Mahadevapura;Malleshwaram;Marathahalli;MG Road;Nagarbhavi;Peenya;Rajajinagar;RT Nagar;Sarjapur Road;Ulsoor;Vijayanagar;Whitefield;Yelahanka;Yeshwanthpur
Bhopal|Arera Colony;Awadhpuri;Ayodhya Bypass;Bairagarh;Berasia Road;Bittan Market;BHEL;Chuna Bhatti;Govindpura;Habibganj;Hoshangabad Road;Indrapuri;Jahangirabad;Karond;Katara Hills;Kohefiza;Kolar Road;Lalghati;MP Nagar;New Market;Old City;Piplani;Saket Nagar;Shahpura;Shivaji Nagar;TT Nagar
Bhubaneswar|Acharya Vihar;Baramunda;Chandrasekharpur;Damana;Ganga Nagar;Jagamara;Jaydev Vihar;Kalinga Nagar;Khandagiri;Laxmisagar;Nayapalli;Old Town;Patia;Pokhariput;Rasulgarh;Saheed Nagar;Sundarpada;Unit 1;Unit 4;Unit 6;Unit 9;Vani Vihar
Chandigarh|Dhanas;Hallo Majra;Industrial Area;Maloya;Mani Majra;Sector 7;Sector 8;Sector 9;Sector 10;Sector 11;Sector 15;Sector 16;Sector 17;Sector 18;Sector 19;Sector 20;Sector 21;Sector 22;Sector 27;Sector 32;Sector 34;Sector 35;Sector 37;Sector 38;Sector 40;Sector 42;Sector 43;Sector 44;Sector 45;Sector 46;Sector 47;Sector 49
Chennai|Adyar;Alandur;Ambattur;Anna Nagar;Ashok Nagar;Avadi;Besant Nagar;Chromepet;Egmore;Guindy;K K Nagar;Kilpauk;Kodambakkam;Madipakkam;Medavakkam;Mogappair;Mylapore;Nungambakkam;Pallavaram;Perambur;Perungudi;Porur;Royapettah;Saidapet;Sholinganallur;T Nagar;Tambaram;Thiruvanmiyur;Triplicane;Vadapalani;Velachery;Virugambakkam
Coimbatore|Edayarpalayam;Ganapathy;Gandhipuram;Kalapatti;Kuniyamuthur;Kovaipudur;Peelamedu;Podanur;Race Course;R S Puram;Ramanathapuram;Saibaba Colony;Saravanampatti;Singanallur;Sulur;Thudiyalur;Town Hall;Ukkadam;Vadavalli
Dehradun|Ballupur;Clement Town;Dalanwala;Defence Colony;Dharampur;Garhi Cantt;Haridwar Road;Jakhan;Karanpur;Mussoorie Road;Nehru Colony;Patel Nagar;Prem Nagar;Race Course;Raipur Road;Rajpur Road;Sahastradhara Road;Vasant Vihar
Delhi|Ashok Vihar;Chandni Chowk;Chhatarpur;Civil Lines;Connaught Place;Defence Colony;Dilshad Garden;Dwarka;Geeta Colony;Green Park;Greater Kailash;Hauz Khas;Janakpuri;Kalkaji;Kamla Nagar;Karol Bagh;Lajpat Nagar;Laxmi Nagar;Malviya Nagar;Mayur Vihar;Model Town;Mukherjee Nagar;Munirka;Najafgarh;Narela;Nehru Place;Okhla;Paharganj;Paschim Vihar;Patel Nagar;Pitampura;Preet Vihar;Punjabi Bagh;Rajouri Garden;Rohini;R K Puram;Saket;Sarojini Nagar;Shahdara;Shalimar Bagh;South Extension;Tilak Nagar;Uttam Nagar;Vasant Kunj;Vasant Vihar;Vikaspuri
Faridabad|Ashoka Enclave;Ballabhgarh;Charmwood Village;Dabua Colony;Greater Faridabad;Green Field Colony;Jawahar Colony;NIT;Old Faridabad;Sainik Colony;Sector 7;Sector 9;Sector 10;Sector 11;Sector 14;Sector 15;Sector 16;Sector 17;Sector 21;Sector 28;Sector 29;Sector 31;Sector 37;Sector 46;Surajkund
Ghaziabad|Crossings Republik;Govindpuram;Indirapuram;Kaushambi;Kavi Nagar;Lohia Nagar;Mohan Nagar;Nehru Nagar;Pratap Vihar;Raj Nagar;Raj Nagar Extension;Rajendra Nagar;Sahibabad;Sanjay Nagar;Shalimar Garden;Shastri Nagar;Vaishali;Vasundhara;Vijay Nagar
Gurugram|Ashok Vihar;Badshahpur;Civil Lines;DLF Phase 1;DLF Phase 2;DLF Phase 3;DLF Phase 4;DLF Phase 5;Golf Course Road;MG Road;New Palam Vihar;Palam Vihar;Sadar Bazaar;Sector 4;Sector 14;Sector 15;Sector 22;Sector 23;Sector 31;Sector 45;Sector 46;Sector 49;Sector 56;Sector 57;Sohna Road;South City 1;South City 2;Sushant Lok
Guwahati|Adabari;Beltola;Bhangagarh;Chandmari;Dispur;Fancy Bazaar;Ganeshguri;Geetanagar;Hatigaon;Jalukbari;Kahilipara;Khanapara;Lachit Nagar;Maligaon;Narengi;Noonmati;Paltan Bazaar;Pan Bazaar;Silpukhuri;Six Mile;Ulubari;Uzan Bazaar;Zoo Road
Gwalior|Anand Nagar;Bahodapur;Chetakpuri;City Centre;DD Nagar;Deendayal Nagar;Gandhi Nagar;Gole Ka Mandir;Govindpuri;Hazira;Jhansi Road;Jinsi Nala;Kampoo;Lashkar;Lalitpur Colony;Madhav Nagar;Maharajpura;Mahalgaon;Morar;Naka Chandravadni;Padav;Patel Nagar;Phool Bagh;Pinto Park;Roshni Ghar Road;Sada;Shinde Ki Chhawani;Sirol;Tansen Nagar;Thatipur;Vinay Nagar
Hyderabad|Abids;Ameerpet;Attapur;Banjara Hills;Begumpet;Charminar;Dilsukhnagar;ECIL;Gachibowli;Habsiguda;HITEC City;Himayatnagar;Jubilee Hills;Kachiguda;Kondapur;Kukatpally;LB Nagar;Madhapur;Malkajgiri;Manikonda;Mehdipatnam;Miyapur;Nallakunta;Nampally;Nizampet;Sainikpuri;Secunderabad;Somajiguda;Tarnaka;Tolichowki;Uppal;Vanasthalipuram
Indore|Annapurna;Bengali Square;Bhanwarkuan;Bicholi Mardana;Chhawni;Geeta Bhawan;Khajrana;Kanadia Road;LIG Colony;Mahalaxmi Nagar;MG Road;New Palasia;Nipania;Old Palasia;Palasia;Pardesipura;Rajendra Nagar;Rajwada;Rau;Sapna Sangeeta;Scheme No 54;Scheme No 78;Sudama Nagar;Super Corridor;Tilak Nagar;Vijay Nagar
Jabalpur|Adhartal;Bargi Hills;Civil Lines;Garha;Gorakhpur;Gwarighat;Karmeta;Madan Mahal;Napier Town;Ranital;Ranjhi;Sadar;Sanjeevani Nagar;Shakti Nagar;Tilwara;Vijay Nagar;Wright Town
Jaipur|Adarsh Nagar;Ajmer Road;Ambabari;Bani Park;Bapu Nagar;C Scheme;Civil Lines;Durgapura;Gopalpura;Jagatpura;Jhotwara;Jawahar Nagar;Lal Kothi;Malviya Nagar;Mansarovar;MI Road;Murlipura;Pratap Nagar;Raja Park;Sanganer;Shastri Nagar;Sitapura;Sodala;Tilak Nagar;Tonk Road;Vaishali Nagar;Vidhyadhar Nagar
Jammu|Bahu Fort;Bakshi Nagar;Bari Brahmana;Channi Himmat;Gandhi Nagar;Gangyal;Janipur;Jewel Chowk;Kunjwani;Nanak Nagar;Panjtirthi;Raghunath Bazaar;Rehari;Roop Nagar;Sainik Colony;Satwari;Shastri Nagar;Talab Tillo;Trikuta Nagar
Jodhpur|Air Force Area;Basni;BJS Colony;Chopasni Housing Board;Chopasni Road;Kudi Bhagtasni;Mahamandir;Mandore;Pal Road;Paota;Pratap Nagar;Ratanada;Residency Road;Sardarpura;Shastri Nagar;Sojati Gate;Soorsagar
Kanpur|Arya Nagar;Ashok Nagar;Barra;Birhana Road;Chakeri;Civil Lines;Gandhi Nagar;Govind Nagar;Gumti No 5;Gwaltoli;Harsh Nagar;Jajmau;Kakadeo;Kalyanpur;Keshav Puram;Kidwai Nagar;Lajpat Nagar;Mall Road;Naubasta;Panki;Pandu Nagar;Ratan Lal Nagar;Rawatpur;Saket Nagar;Shastri Nagar;Shyam Nagar;Swaroop Nagar;Tilak Nagar;Vikas Nagar;Yashoda Nagar
Kochi|Aluva;Cheranalloor;Edappally;Elamakkara;Ernakulam South;Fort Kochi;Kadavanthra;Kakkanad;Kaloor;Kalamassery;Maradu;Marine Drive;Mattancherry;MG Road;Palarivattom;Palluruthy;Panampilly Nagar;Thevara;Thoppumpady;Thrikkakara;Tripunithura;Vennala;Vyttila
Kolkata|Alipore;Ballygunge;Bansdroni;Barasat;Behala;Beliaghata;Bhowanipore;Dum Dum;Entally;Garia;Gariahat;Hatibagan;Howrah;Jadavpur;Kasba;Kankurgachi;Lake Town;Maniktala;Naktala;New Alipore;New Town;Park Circus;Park Street;Rajarhat;Salt Lake;Shyambazar;Sealdah;Tollygunge;Ultadanga
Kota|Baran Road;Borkhera;Chambal Garden;Chawani;Dadabari;Gumanpura;Indra Vihar;Jawahar Nagar;Kunhadi;Landmark City;Mahaveer Nagar;Nayapura;Rajeev Gandhi Nagar;Rampura;Rangbari;R K Puram;Shrinathpuram;Station Area;Talwandi;Vigyan Nagar
Lucknow|Alambagh;Aliganj;Aminabad;Ashiyana;Chinhat;Chowk;Dalibagh;Daliganj;Faizabad Road;Gomti Nagar;Gomti Nagar Extension;Hazratganj;Husainganj;Indira Nagar;Jankipuram;Kaiserbagh;Kanpur Road;Krishna Nagar;Mahanagar;Munshi Pulia;Nirala Nagar;Nishatganj;Rajajipuram;Raebareli Road;Sushant Golf City;Telibagh;Thakurganj;Vikas Nagar;Vrindavan Yojana
Ludhiana|Aggar Nagar;BRS Nagar;Basti Jodhewal;Chandigarh Road;Civil Lines;Dugri;Dholewal;Ferozepur Road;Ghumar Mandi;Gill Road;Haibowal;Jamalpur;Model Gram;Model Town;Pakhowal Road;Rajguru Nagar;Salem Tabri;Sarabha Nagar;Shimlapuri;Sherpur
Madurai|Anaiyur;Anna Nagar;Arapalayam;Avaniyapuram;Bypass Road;Goripalayam;K K Nagar;K Pudur;Mattuthavani;Othakadai;Palanganatham;S S Colony;Sellur;Simmakkal;Tallakulam;Teppakulam;Thirunagar;Tirupparankundram;Villapuram;Vilangudi
Mumbai|Andheri East;Andheri West;Bandra East;Bandra West;Bhandup;Borivali East;Borivali West;Byculla;Chembur;Colaba;Dadar;Dahisar;Dharavi;Fort;Ghatkopar;Goregaon East;Goregaon West;Jogeshwari;Juhu;Kandivali East;Kandivali West;Khar;Kurla;Lower Parel;Malad East;Malad West;Marine Lines;Matunga;Mulund;Parel;Powai;Santacruz;Sion;Vikhroli;Vile Parle;Wadala;Worli
Mysuru|Bannimantap;Bogadi;Chamundipuram;Gokulam;Hebbal;Hootagalli;J P Nagar;Jayalakshmipuram;Kuvempunagar;Lakshmipuram;Nazarbad;Ramakrishna Nagar;Saraswathipuram;Siddhartha Layout;Srirampura;T K Layout;Udayagiri;Vijayanagar;Vontikoppal;Yadavagiri
Nagpur|Ajni;Bajaj Nagar;Besa;Civil Lines;Dharampeth;Dhantoli;Friends Colony;Gandhibagh;Hingna Road;Itwari;Jaripatka;Katol Road;Khamla;Laxmi Nagar;Mahal;Manewada;Manish Nagar;Nandanvan;Narendra Nagar;Pratap Nagar;Ramdaspeth;Sadar;Sakkardara;Sitabuldi;Trimurti Nagar;Wadi;Wardha Road
Nashik|Adgaon;Ambad;Ashok Stambh;CIDCO;College Road;Deolali;Dwarka;Gangapur Road;Indira Nagar;Jail Road;Mahatma Nagar;Makhmalabad;Mhasrul;Nashik Road;Panchavati;Pathardi Phata;Satpur;Sharanpur Road;Trimbak Road
Noida|Greater Noida;Greater Noida West;Sector 11;Sector 12;Sector 15;Sector 18;Sector 19;Sector 22;Sector 25;Sector 26;Sector 27;Sector 29;Sector 34;Sector 37;Sector 39;Sector 41;Sector 44;Sector 45;Sector 46;Sector 50;Sector 51;Sector 52;Sector 61;Sector 62;Sector 63;Sector 74;Sector 75;Sector 76;Sector 77;Sector 78;Sector 82;Sector 93;Sector 100;Sector 104;Sector 110;Sector 119;Sector 121;Sector 128;Sector 137;Sector 150
Patna|Anisabad;Ashiana Nagar;Bailey Road;Bankipore;Boring Road;Danapur;Digha;Exhibition Road;Gandhi Maidan;Gardanibagh;Gola Road;Gulzarbagh;Kadamkuan;Kankarbagh;Khagaul;Kidwaipuri;Kurji;Mithapur;Patliputra Colony;Patna City;Phulwari Sharif;Raja Bazaar;Rajendra Nagar;Rajiv Nagar;Rukanpura;Saguna More
Prayagraj|Allahpur;Allenganj;Ashok Nagar;Chowk;Civil Lines;Colonelganj;Daraganj;George Town;Govindpur;Jhalwa;Jhunsi;Kareli;Katra;Kydganj;Lukerganj;Mumfordganj;Naini;Phaphamau;Preetam Nagar;Rajrooppur;Rambagh;Sulem Sarai;Tagore Town;Teliyarganj
Pune|Aundh;Balewadi;Baner;Bavdhan;Bhosari;Bibwewadi;Camp;Chinchwad;Deccan Gymkhana;Dhankawadi;Dhanori;Hadapsar;Hinjawadi;Kalyani Nagar;Karve Nagar;Katraj;Kharadi;Kondhwa;Koregaon Park;Kothrud;Magarpatta;Model Colony;Nigdi;Pashan;Pimple Saudagar;Pimpri;Sadashiv Peth;Shivajinagar;Sinhagad Road;Swargate;Undri;Viman Nagar;Vishrantwadi;Wagholi;Wakad;Wanowrie;Warje
Raipur|Amanaka;Avanti Vihar;Byron Bazaar;Changorabhata;Civil Lines;Devendra Nagar;Fafadih;Gudhiyari;Kota;Mowa;Naya Raipur;Pachpedi Naka;Pandri;Purani Basti;Raja Talab;Sadar Bazaar;Samta Colony;Shankar Nagar;Sundar Nagar;Tatibandh;Telibandha;Tikrapara
Rajkot|150 Feet Ring Road;Amin Marg;Bhaktinagar;Gandhigram;Jamnagar Road;Kalawad Road;Kothariya Road;Kuvadva Road;Mavdi;Mota Mava;Nana Mava Road;Race Course;Raiya Road;Sadar;Sadhu Vaswani Road;University Road;Yagnik Road
Ranchi|Argora;Ashok Nagar;Bariatu;Booty More;Chutia;Dhurwa;Doranda;Harmu;Hatia;Hindpiri;Hinoo;Kanke Road;Kantatoli;Kokar;Lalpur;Main Road;Morabadi;Namkum;Pundag;Ratu Road;Tatisilwai;Tupudana
Surat|Adajan;Althan;Amroli;Athwalines;Bhatar;Bhestan;City Light;Dindoli;Dumas Road;Ghod Dod Road;Katargam;Limbayat;Mota Varachha;Nanpura;Olpad;Pal;Palanpur Patia;Parle Point;Piplod;Rander;Ring Road;Sachin;Udhna;Varachha;Ved Road;Vesu;VIP Road
Thiruvananthapuram|Ambalamukku;Attingal;Enchakkal;Jagathy;Kaimanam;Karamana;Kazhakkoottam;Kesavadasapuram;Kowdiar;Medical College;Nanthancode;Nemom;Palayam;Pattom;Peroorkada;Poojappura;Sasthamangalam;Sreekaryam;Thampanoor;Thirumala;Ulloor;Vattiyoorkavu;Vazhuthacaud
Vadodara|Akota;Alkapuri;Atladara;Bhayli;Chhani;Fatehgunj;Gorwa;Gotri;Harni;Karelibaug;Makarpura;Mandvi;Manjalpur;Nizampura;Old Padra Road;Productivity Road;Race Course;Sama;Sayajigunj;Subhanpura;Tandalja;Tarsali;Vasna Road;Waghodia Road
Varanasi|Assi;Bhelupur;Bhojubir;Cantonment;Chetganj;Chowk;DLW;Durgakund;Godowlia;Kabir Chaura;Lahartara;Lalpur;Lanka;Mahmoorganj;Maldahiya;Nadesar;Pandeypur;Ramnagar;Samne Ghat;Sarnath;Shivpur;Sigra;Sunderpur
Vijayawada|Auto Nagar;Ajith Singh Nagar;Benz Circle;Bhavanipuram;Gannavaram;Gollapudi;Governorpet;Gunadala;Kanuru;Labbipet;Moghalrajpuram;One Town;Patamata;Poranki;Satyanarayanapuram;Suryaraopet;Tadigadapa;Tadepalli
Visakhapatnam|Akkayyapalem;Arilova;Asilmetta;Beach Road;Daba Gardens;Dwaraka Nagar;Gajuwaka;Gopalapatnam;Jagadamba;Kancharapalem;Lawsons Bay Colony;Madhurawada;Maharanipeta;Marripalem;MVP Colony;Murali Nagar;NAD Junction;Pendurthi;Rushikonda;Seethammadhara;Siripuram;Steel Plant Township;Yendada
''';
