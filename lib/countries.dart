/// A city users can pick when their device location cannot be used.
class City {
  const City(this.name, this.latitude, this.longitude);

  final String name;
  final double latitude;
  final double longitude;
}

/// A country or region people can register from.
class Country {
  const Country({
    required this.isoCode,
    required this.name,
    required this.dialCode,
    required this.currency,
    required this.cities,
  });

  final String isoCode;
  final String name;

  /// International calling code without the leading plus sign.
  final String dialCode;

  /// ISO 4217 currency code.
  final String currency;

  /// Always has at least one city, sorted by name.
  final List<City> cities;
}

final List<Country> countries = _parseCountries();

final Country defaultCountry =
    countries.firstWhere((country) => country.isoCode == 'IN');

List<Country> _parseCountries() {
  final parsed = [
    for (final line in _countryTable.trim().split('\n'))
      _parseCountry(line.trim()),
  ];
  return parsed..sort((a, b) => a.name.compareTo(b.name));
}

Country _parseCountry(String line) {
  final [isoCode, name, dialCode, currency, cityList] = line.split('|');
  final cities = [
    for (final entry in cityList.split(';'))
      if (entry.split(',') case [final city, final latitude, final longitude])
        City(city, double.parse(latitude), double.parse(longitude)),
  ]..sort((a, b) => a.name.compareTo(b.name));
  return Country(
    isoCode: isoCode,
    name: name,
    dialCode: dialCode,
    currency: currency,
    cities: cities,
  );
}

// ISO code | name | calling code | currency | city,latitude,longitude;...
const _countryTable = '''
AF|Afghanistan|93|AFN|Kabul,34.56,69.21;Herat,34.35,62.20;Kandahar,31.61,65.71
AL|Albania|355|ALL|Tirana,41.33,19.82
DZ|Algeria|213|DZD|Algiers,36.75,3.06;Oran,35.70,-0.63
AD|Andorra|376|EUR|Andorra la Vella,42.51,1.52
AO|Angola|244|AOA|Luanda,-8.84,13.23
AG|Antigua and Barbuda|1268|XCD|Saint John's,17.12,-61.85
AR|Argentina|54|ARS|Buenos Aires,-34.60,-58.38;Cordoba,-31.42,-64.18;Rosario,-32.95,-60.64
AM|Armenia|374|AMD|Yerevan,40.18,44.51
AU|Australia|61|AUD|Canberra,-35.28,149.13;Sydney,-33.87,151.21;Melbourne,-37.81,144.96;Brisbane,-27.47,153.03;Perth,-31.95,115.86;Adelaide,-34.93,138.60
AT|Austria|43|EUR|Vienna,48.21,16.37;Graz,47.07,15.44
AZ|Azerbaijan|994|AZN|Baku,40.41,49.87
BS|Bahamas|1242|BSD|Nassau,25.05,-77.36
BH|Bahrain|973|BHD|Manama,26.23,50.59
BD|Bangladesh|880|BDT|Dhaka,23.81,90.41;Chittagong,22.36,91.78;Khulna,22.85,89.54;Sylhet,24.89,91.87
BB|Barbados|1246|BBD|Bridgetown,13.10,-59.61
BY|Belarus|375|BYN|Minsk,53.90,27.56
BE|Belgium|32|EUR|Brussels,50.85,4.35;Antwerp,51.22,4.40
BZ|Belize|501|BZD|Belmopan,17.25,-88.76;Belize City,17.50,-88.20
BJ|Benin|229|XOF|Porto-Novo,6.50,2.63;Cotonou,6.37,2.43
BT|Bhutan|975|BTN|Thimphu,27.47,89.64
BO|Bolivia|591|BOB|La Paz,-16.49,-68.12;Santa Cruz,-17.78,-63.18
BA|Bosnia and Herzegovina|387|BAM|Sarajevo,43.86,18.41
BW|Botswana|267|BWP|Gaborone,-24.63,25.92
BR|Brazil|55|BRL|Brasilia,-15.79,-47.88;Sao Paulo,-23.55,-46.63;Rio de Janeiro,-22.91,-43.17;Salvador,-12.97,-38.50;Fortaleza,-3.73,-38.53
BN|Brunei|673|BND|Bandar Seri Begawan,4.90,114.94
BG|Bulgaria|359|EUR|Sofia,42.70,23.32
BF|Burkina Faso|226|XOF|Ouagadougou,12.37,-1.52
BI|Burundi|257|BIF|Gitega,-3.43,29.93;Bujumbura,-3.38,29.36
KH|Cambodia|855|KHR|Phnom Penh,11.56,104.92
CM|Cameroon|237|XAF|Yaounde,3.85,11.50;Douala,4.05,9.70
CA|Canada|1|CAD|Ottawa,45.42,-75.70;Toronto,43.65,-79.38;Montreal,45.50,-73.57;Vancouver,49.28,-123.12;Calgary,51.05,-114.07;Edmonton,53.55,-113.49
CV|Cape Verde|238|CVE|Praia,14.93,-23.51
CF|Central African Republic|236|XAF|Bangui,4.39,18.56
TD|Chad|235|XAF|N'Djamena,12.13,15.06
CL|Chile|56|CLP|Santiago,-33.45,-70.67
CN|China|86|CNY|Beijing,39.90,116.41;Shanghai,31.23,121.47;Guangzhou,23.13,113.26;Shenzhen,22.54,114.06;Chengdu,30.57,104.07
CO|Colombia|57|COP|Bogota,4.71,-74.07;Medellin,6.24,-75.58;Cali,3.45,-76.53
KM|Comoros|269|KMF|Moroni,-11.70,43.26
CG|Congo|242|XAF|Brazzaville,-4.26,15.24
CD|Congo (Democratic Republic)|243|CDF|Kinshasa,-4.44,15.27;Lubumbashi,-11.66,27.48
CR|Costa Rica|506|CRC|San Jose,9.93,-84.08
CI|Cote d'Ivoire|225|XOF|Yamoussoukro,6.83,-5.29;Abidjan,5.36,-4.01
HR|Croatia|385|EUR|Zagreb,45.82,15.98
CU|Cuba|53|CUP|Havana,23.11,-82.37
CY|Cyprus|357|EUR|Nicosia,35.19,33.38
CZ|Czechia|420|CZK|Prague,50.08,14.44;Brno,49.20,16.61
DK|Denmark|45|DKK|Copenhagen,55.68,12.57;Aarhus,56.16,10.20
DJ|Djibouti|253|DJF|Djibouti,11.59,43.15
DM|Dominica|1767|XCD|Roseau,15.30,-61.39
DO|Dominican Republic|1809|DOP|Santo Domingo,18.49,-69.93
EC|Ecuador|593|USD|Quito,-0.18,-78.47;Guayaquil,-2.17,-79.92
EG|Egypt|20|EGP|Cairo,30.04,31.24;Alexandria,31.20,29.92
SV|El Salvador|503|USD|San Salvador,13.69,-89.22
GQ|Equatorial Guinea|240|XAF|Malabo,3.75,8.78
ER|Eritrea|291|ERN|Asmara,15.32,38.93
EE|Estonia|372|EUR|Tallinn,59.44,24.75
SZ|Eswatini|268|SZL|Mbabane,-26.32,31.14
ET|Ethiopia|251|ETB|Addis Ababa,9.03,38.74
FJ|Fiji|679|FJD|Suva,-18.14,178.44
FI|Finland|358|EUR|Helsinki,60.17,24.94
FR|France|33|EUR|Paris,48.86,2.35;Marseille,43.30,5.37;Lyon,45.76,4.84;Toulouse,43.60,1.44
GA|Gabon|241|XAF|Libreville,0.42,9.47
GM|Gambia|220|GMD|Banjul,13.45,-16.58
GE|Georgia|995|GEL|Tbilisi,41.72,44.83
DE|Germany|49|EUR|Berlin,52.52,13.41;Munich,48.14,11.58;Hamburg,53.55,9.99;Frankfurt,50.11,8.68;Cologne,50.94,6.96
GH|Ghana|233|GHS|Accra,5.60,-0.19;Kumasi,6.69,-1.62
GR|Greece|30|EUR|Athens,37.98,23.73;Thessaloniki,40.64,22.94
GD|Grenada|1473|XCD|Saint George's,12.06,-61.75
GT|Guatemala|502|GTQ|Guatemala City,14.63,-90.51
GN|Guinea|224|GNF|Conakry,9.64,-13.58
GW|Guinea-Bissau|245|XOF|Bissau,11.88,-15.62
GY|Guyana|592|GYD|Georgetown,6.80,-58.16
HT|Haiti|509|HTG|Port-au-Prince,18.54,-72.34
HN|Honduras|504|HNL|Tegucigalpa,14.07,-87.19
HK|Hong Kong|852|HKD|Hong Kong,22.32,114.17
HU|Hungary|36|HUF|Budapest,47.50,19.04
IS|Iceland|354|ISK|Reykjavik,64.15,-21.94
IN|India|91|INR|Agra,27.1767,78.0081;Ahmedabad,23.0225,72.5714;Amritsar,31.6340,74.8723;Bengaluru,12.9716,77.5946;Bhopal,23.2599,77.4126;Bhubaneswar,20.2961,85.8245;Chandigarh,30.7333,76.7794;Chennai,13.0827,80.2707;Coimbatore,11.0168,76.9558;Dehradun,30.3165,78.0322;Delhi,28.6139,77.2090;Faridabad,28.4089,77.3178;Ghaziabad,28.6692,77.4538;Gurugram,28.4595,77.0266;Guwahati,26.1445,91.7362;Gwalior,26.2183,78.1828;Hyderabad,17.3850,78.4867;Indore,22.7196,75.8577;Jabalpur,23.1815,79.9864;Jaipur,26.9124,75.7873;Jammu,32.7266,74.8570;Jodhpur,26.2389,73.0243;Kanpur,26.4499,80.3319;Kochi,9.9312,76.2673;Kolkata,22.5726,88.3639;Kota,25.2138,75.8648;Lucknow,26.8467,80.9462;Ludhiana,30.9010,75.8573;Madurai,9.9252,78.1198;Mumbai,19.0760,72.8777;Mysuru,12.2958,76.6394;Nagpur,21.1458,79.0882;Nashik,19.9975,73.7898;Noida,28.5355,77.3910;Patna,25.5941,85.1376;Prayagraj,25.4358,81.8463;Pune,18.5204,73.8567;Raipur,21.2514,81.6296;Rajkot,22.3039,70.8022;Ranchi,23.3441,85.3096;Surat,21.1702,72.8311;Thiruvananthapuram,8.5241,76.9366;Vadodara,22.3072,73.1812;Varanasi,25.3176,82.9739;Vijayawada,16.5062,80.6480;Visakhapatnam,17.6868,83.2185
ID|Indonesia|62|IDR|Jakarta,-6.21,106.85;Surabaya,-7.26,112.75;Bandung,-6.92,107.62;Medan,3.60,98.67
IR|Iran|98|IRR|Tehran,35.69,51.39;Mashhad,36.26,59.62;Isfahan,32.65,51.67
IQ|Iraq|964|IQD|Baghdad,33.31,44.37;Basra,30.51,47.78;Erbil,36.19,44.01
IE|Ireland|353|EUR|Dublin,53.35,-6.26;Cork,51.90,-8.47
IL|Israel|972|ILS|Jerusalem,31.77,35.21;Tel Aviv,32.09,34.78;Haifa,32.79,34.99
IT|Italy|39|EUR|Rome,41.90,12.50;Milan,45.46,9.19;Naples,40.85,14.27;Turin,45.07,7.69
JM|Jamaica|1876|JMD|Kingston,17.97,-76.79
JP|Japan|81|JPY|Tokyo,35.68,139.69;Osaka,34.69,135.50;Nagoya,35.18,136.91;Fukuoka,33.59,130.40;Sapporo,43.06,141.35
JO|Jordan|962|JOD|Amman,31.95,35.93
KZ|Kazakhstan|7|KZT|Astana,51.17,71.43;Almaty,43.24,76.89
KE|Kenya|254|KES|Nairobi,-1.29,36.82;Mombasa,-4.04,39.67
KI|Kiribati|686|AUD|South Tarawa,1.33,172.98
XK|Kosovo|383|EUR|Pristina,42.66,21.17
KW|Kuwait|965|KWD|Kuwait City,29.38,47.99
KG|Kyrgyzstan|996|KGS|Bishkek,42.87,74.59
LA|Laos|856|LAK|Vientiane,17.98,102.63
LV|Latvia|371|EUR|Riga,56.95,24.11
LB|Lebanon|961|LBP|Beirut,33.89,35.50
LS|Lesotho|266|LSL|Maseru,-29.31,27.48
LR|Liberia|231|LRD|Monrovia,6.30,-10.80
LY|Libya|218|LYD|Tripoli,32.89,13.19;Benghazi,32.12,20.09
LI|Liechtenstein|423|CHF|Vaduz,47.14,9.52
LT|Lithuania|370|EUR|Vilnius,54.69,25.28
LU|Luxembourg|352|EUR|Luxembourg,49.61,6.13
MO|Macau|853|MOP|Macau,22.20,113.54
MG|Madagascar|261|MGA|Antananarivo,-18.88,47.51
MW|Malawi|265|MWK|Lilongwe,-13.96,33.77;Blantyre,-15.79,35.01
MY|Malaysia|60|MYR|Kuala Lumpur,3.14,101.69;George Town,5.41,100.34;Johor Bahru,1.49,103.74
MV|Maldives|960|MVR|Male,4.18,73.51
ML|Mali|223|XOF|Bamako,12.64,-8.00
MT|Malta|356|EUR|Valletta,35.90,14.51
MH|Marshall Islands|692|USD|Majuro,7.09,171.38
MR|Mauritania|222|MRU|Nouakchott,18.08,-15.98
MU|Mauritius|230|MUR|Port Louis,-20.16,57.50
MX|Mexico|52|MXN|Mexico City,19.43,-99.13;Guadalajara,20.67,-103.35;Monterrey,25.69,-100.32
FM|Micronesia|691|USD|Palikir,6.92,158.16
MD|Moldova|373|MDL|Chisinau,47.01,28.86
MC|Monaco|377|EUR|Monaco,43.74,7.42
MN|Mongolia|976|MNT|Ulaanbaatar,47.89,106.91
ME|Montenegro|382|EUR|Podgorica,42.43,19.26
MA|Morocco|212|MAD|Rabat,34.02,-6.84;Casablanca,33.57,-7.59;Marrakesh,31.63,-8.00
MZ|Mozambique|258|MZN|Maputo,-25.97,32.57
MM|Myanmar|95|MMK|Naypyidaw,19.76,96.08;Yangon,16.87,96.20;Mandalay,21.96,96.09
NA|Namibia|264|NAD|Windhoek,-22.56,17.07
NR|Nauru|674|AUD|Yaren,-0.55,166.92
NP|Nepal|977|NPR|Kathmandu,27.72,85.32;Pokhara,28.21,83.99;Biratnagar,26.45,87.27
NL|Netherlands|31|EUR|Amsterdam,52.37,4.90;Rotterdam,51.92,4.48;The Hague,52.07,4.30
NZ|New Zealand|64|NZD|Wellington,-41.29,174.78;Auckland,-36.85,174.76;Christchurch,-43.53,172.64
NI|Nicaragua|505|NIO|Managua,12.11,-86.24
NE|Niger|227|XOF|Niamey,13.51,2.13
NG|Nigeria|234|NGN|Abuja,9.08,7.40;Lagos,6.52,3.38;Kano,12.00,8.52;Ibadan,7.38,3.95;Port Harcourt,4.82,7.05
KP|North Korea|850|KPW|Pyongyang,39.04,125.76
MK|North Macedonia|389|MKD|Skopje,42.00,21.43
NO|Norway|47|NOK|Oslo,59.91,10.75;Bergen,60.39,5.32
OM|Oman|968|OMR|Muscat,23.59,58.41;Salalah,17.02,54.09
PK|Pakistan|92|PKR|Islamabad,33.68,73.05;Karachi,24.86,67.00;Lahore,31.52,74.36;Faisalabad,31.45,73.14;Peshawar,34.02,71.52
PW|Palau|680|USD|Ngerulmud,7.50,134.62
PS|Palestine|970|ILS|Ramallah,31.90,35.20;Gaza,31.50,34.47
PA|Panama|507|PAB|Panama City,8.98,-79.52
PG|Papua New Guinea|675|PGK|Port Moresby,-9.44,147.18
PY|Paraguay|595|PYG|Asuncion,-25.26,-57.58
PE|Peru|51|PEN|Lima,-12.05,-77.04;Arequipa,-16.41,-71.54
PH|Philippines|63|PHP|Manila,14.60,120.98;Cebu City,10.32,123.89;Davao City,7.19,125.46
PL|Poland|48|PLN|Warsaw,52.23,21.01;Krakow,50.06,19.94;Wroclaw,51.11,17.04
PT|Portugal|351|EUR|Lisbon,38.72,-9.14;Porto,41.15,-8.61
PR|Puerto Rico|1787|USD|San Juan,18.47,-66.11
QA|Qatar|974|QAR|Doha,25.29,51.53
RO|Romania|40|RON|Bucharest,44.43,26.10;Cluj-Napoca,46.77,23.59
RU|Russia|7|RUB|Moscow,55.76,37.62;Saint Petersburg,59.93,30.34;Novosibirsk,55.03,82.92;Yekaterinburg,56.84,60.61
RW|Rwanda|250|RWF|Kigali,-1.94,30.06
KN|Saint Kitts and Nevis|1869|XCD|Basseterre,17.30,-62.72
LC|Saint Lucia|1758|XCD|Castries,14.01,-60.99
VC|Saint Vincent and the Grenadines|1784|XCD|Kingstown,13.16,-61.22
WS|Samoa|685|WST|Apia,-13.83,-171.76
SM|San Marino|378|EUR|San Marino,43.94,12.45
ST|Sao Tome and Principe|239|STN|Sao Tome,0.34,6.73
SA|Saudi Arabia|966|SAR|Riyadh,24.71,46.68;Jeddah,21.49,39.19;Mecca,21.39,39.86;Medina,24.52,39.57;Dammam,26.42,50.09
SN|Senegal|221|XOF|Dakar,14.72,-17.47
RS|Serbia|381|RSD|Belgrade,44.79,20.45
SC|Seychelles|248|SCR|Victoria,-4.62,55.45
SL|Sierra Leone|232|SLE|Freetown,8.47,-13.23
SG|Singapore|65|SGD|Singapore,1.35,103.82
SK|Slovakia|421|EUR|Bratislava,48.15,17.11
SI|Slovenia|386|EUR|Ljubljana,46.06,14.51
SB|Solomon Islands|677|SBD|Honiara,-9.43,159.95
SO|Somalia|252|SOS|Mogadishu,2.05,45.32
ZA|South Africa|27|ZAR|Pretoria,-25.75,28.19;Johannesburg,-26.20,28.05;Cape Town,-33.92,18.42;Durban,-29.86,31.02
KR|South Korea|82|KRW|Seoul,37.57,126.98;Busan,35.18,129.08;Incheon,37.46,126.71
SS|South Sudan|211|SSP|Juba,4.86,31.57
ES|Spain|34|EUR|Madrid,40.42,-3.70;Barcelona,41.39,2.17;Valencia,39.47,-0.38;Seville,37.39,-5.98
LK|Sri Lanka|94|LKR|Colombo,6.93,79.86;Kandy,7.29,80.63;Jaffna,9.66,80.01
SD|Sudan|249|SDG|Khartoum,15.50,32.56
SR|Suriname|597|SRD|Paramaribo,5.85,-55.20
SE|Sweden|46|SEK|Stockholm,59.33,18.07;Gothenburg,57.71,11.97
CH|Switzerland|41|CHF|Bern,46.95,7.45;Zurich,47.38,8.54;Geneva,46.20,6.14
SY|Syria|963|SYP|Damascus,33.51,36.28;Aleppo,36.20,37.13
TW|Taiwan|886|TWD|Taipei,25.03,121.57;Kaohsiung,22.63,120.30
TJ|Tajikistan|992|TJS|Dushanbe,38.56,68.79
TZ|Tanzania|255|TZS|Dodoma,-6.16,35.75;Dar es Salaam,-6.79,39.21
TH|Thailand|66|THB|Bangkok,13.76,100.50;Chiang Mai,18.79,98.98
TL|Timor-Leste|670|USD|Dili,-8.56,125.56
TG|Togo|228|XOF|Lome,6.13,1.22
TO|Tonga|676|TOP|Nuku'alofa,-21.14,-175.20
TT|Trinidad and Tobago|1868|TTD|Port of Spain,10.65,-61.50
TN|Tunisia|216|TND|Tunis,36.81,10.18
TR|Turkey|90|TRY|Ankara,39.93,32.86;Istanbul,41.01,28.98;Izmir,38.42,27.14
TM|Turkmenistan|993|TMT|Ashgabat,37.96,58.33
TV|Tuvalu|688|AUD|Funafuti,-8.52,179.20
UG|Uganda|256|UGX|Kampala,0.35,32.58
UA|Ukraine|380|UAH|Kyiv,50.45,30.52;Kharkiv,49.99,36.23;Odesa,46.48,30.72;Lviv,49.84,24.03
AE|United Arab Emirates|971|AED|Abu Dhabi,24.45,54.38;Dubai,25.20,55.27;Sharjah,25.35,55.41
GB|United Kingdom|44|GBP|London,51.51,-0.13;Birmingham,52.49,-1.89;Manchester,53.48,-2.24;Glasgow,55.86,-4.25;Edinburgh,55.95,-3.19;Cardiff,51.48,-3.18;Belfast,54.60,-5.93;Leeds,53.80,-1.55
US|United States|1|USD|Washington DC,38.91,-77.04;New York,40.71,-74.01;Los Angeles,34.05,-118.24;Chicago,41.88,-87.63;Houston,29.76,-95.37;Phoenix,33.45,-112.07;Philadelphia,39.95,-75.17;Dallas,32.78,-96.80;San Francisco,37.77,-122.42;Seattle,47.61,-122.33;Boston,42.36,-71.06;Miami,25.76,-80.19;Atlanta,33.75,-84.39;Denver,39.74,-104.99
UY|Uruguay|598|UYU|Montevideo,-34.90,-56.16
UZ|Uzbekistan|998|UZS|Tashkent,41.30,69.24;Samarkand,39.65,66.96
VU|Vanuatu|678|VUV|Port Vila,-17.73,168.32
VA|Vatican City|39|EUR|Vatican City,41.90,12.45
VE|Venezuela|58|VES|Caracas,10.48,-66.90;Maracaibo,10.65,-71.65
VN|Vietnam|84|VND|Hanoi,21.03,105.85;Ho Chi Minh City,10.82,106.63;Da Nang,16.05,108.20
YE|Yemen|967|YER|Sanaa,15.37,44.19;Aden,12.79,45.02
ZM|Zambia|260|ZMW|Lusaka,-15.39,28.32
ZW|Zimbabwe|263|ZWG|Harare,-17.83,31.05;Bulawayo,-20.15,28.58
''';
