(Released ADIF Version 3.1.8, updated 2026-10-12)

# **Amateur Data Interchange Format (ADIF) Specification**

## **Table of Contents**

1. [Introduction](#Introduction)
    1. [Background](#Introduction_Background)
    2. [Development](#Introduction_Development)
    3. [Terminology](#Introduction_Terminology)
    4. [Applicability](#Introduction_Applicability)
    5. [Support of Fields](#Introduction_Support_of_Fields)
    6. [Changes from Previous Versions](#Introduction_Changes_from_Previous_Versions)
2. [Policies](#Policies)
    1. [Upward Compatibility](#Upward_Compatibility)
    2. [Deprecation](#Deprecation)
    3. [Deletion](#Deletion)
3. [Data Types, Enumerations, and Fields](#Data_Types_Enumerations_and_Fields)
    1. [Data Types](#Data_Types)\
       [AwardList (import-only)](#AwardList), \
       [Boolean](#Boolean), \
       [Character](#Character),  [CreditList](#CreditList), \
       [Date](#Date),  [Digit](#Digit), \
       [Enumeration](#Enumeration), \
       [GridSquare](#GridSquare),  [GridSquareExt](#GridSquareExt),  [GridSquareList](#GridSquareList), \
       [Integer](#Integer),  [IntlCharacter](#IntlCharacter),  [IntlMultilineString](#IntlMultilineString),  [IntlString](#IntlString),  [IOTARefNo](#IOTARefNo), \
       [Location](#Location), \
       [MultilineString](#MultilineString), \
       [Number](#Number), \
       [PositiveInteger](#PositiveInteger),  [POTARef](#POTARef),  [POTARefList](#POTARefList), \
       [SecondarySubdivisionList](#SecondarySubdivisionList),  [SecondaryAdministrativeSubdivisionListAlt](#SecondaryAdministrativeSubdivisionListAlt),  [SOTARef](#SOTARef),  [SponsoredAwardList](#SponsoredAwardList),  [String](#String), \
       [Time](#Time), \
       [WWFFRef](#WWFFRef)
    2. [Enumerations](#Enumerations)\
       [Ant\_Path](#ANT_PATH_Enumeration),  [ARRL Section](#ARRL_Section_Enumeration),  [Award (import-only)](#Award_Enumeration), \
       [Band](#Band_Enumeration), \
       [Contest ID](#Contest_ID),  [Continent](#Continent_Enumeration),  [Credit](#Credit_Enumeration), \
       [DXCC Entity Code](#DXCC_Entity_Code_Enumeration), \
       [EQSL\_AG](#EQSL_AG_Enumeration), \
       [Mode](#Mode_Enumeration),  [Morse Key Type](#Morse_Key_Type_Enumeration), \
       [Primary Administrative Subdivision](#Primary_Administrative_Subdivision),  [Propagation Mode](#Propagation_Mode_Enumeration), \
       [QSL Medium](#QSLMedium_Enumeration),  [QSL Rcvd](#QSLRcvd_Enumeration),  [QSL Sent](#QSLSent_Enumeration),  [QSL Via](#QSLVia_Enumeration),  [QSO Complete](#QSOComplete_Enumeration),  [QSO Download Status](#QSODownloadStatus_Enumeration),  [QSO Upload Status](#QSOUploadStatus_Enumeration), \
       [Region](#Region_Enumeration), \
       [Secondary Administrative Subdivision](#Secondary_Administrative_Subdivision),  [Secondary Administrative Subdivision Alt](#Secondary_Administrative_Subdivision_Alt),  [Sponsored Award](#SponsoredAward_Enumeration),  [Submode](#Submode_Enumeration)
    3. [Fields](#Fields)
        1. [ADIF-defined Fields](#ADIF_defined_Fields)
            1. [Header Fields](#Header_Fields)\
               [ADIF\_VER](#Header_Field_ADIF_VER), \
               [CREATED\_TIMESTAMP](#Header_Field_CREATED_TIMESTAMP), \
               [PROGRAMID](#Header_Field_PROGRAMID),  [PROGRAMVERSION](#Header_Field_PROGRAMVERSION), \
               [USERDEF*n*](#Header_Field_USERDEF)
            2. [QSO Fields](#QSO_Fields)\
               [ADDRESS](#QSO_Field_ADDRESS),  [ADDRESS\_INTL](#QSO_Field_ADDRESS_INTL),  [AGE](#QSO_Field_AGE),  [ALTITUDE](#QSO_Field_ALTITUDE),  [ANT\_AZ](#QSO_Field_ANT_AZ),  [ANT\_EL](#QSO_Field_ANT_EL),  [ANT\_PATH](#QSO_Field_ANT_PATH),  [ARRL\_SECT](#QSO_Field_ARRL_SECT),  [AWARD\_GRANTED](#QSO_Field_AWARD_GRANTED),  [AWARD\_SUBMITTED](#QSO_Field_AWARD_SUBMITTED),  [A\_INDEX](#QSO_Field_A_INDEX), \
               [BAND](#QSO_Field_BAND),  [BAND\_RX](#QSO_Field_BAND_RX), \
               [CALL](#QSO_Field_CALL),  [CHECK](#QSO_Field_CHECK),  [CLASS](#QSO_Field_CLASS),  [CLUBLOG\_QSO\_UPLOAD\_DATE](#QSO_Field_CLUBLOG_QSO_UPLOAD_DATE),  [CLUBLOG\_QSO\_UPLOAD\_STATUS](#QSO_Field_CLUBLOG_QSO_UPLOAD_STATUS),  [CNTY](#QSO_Field_CNTY),  [CNTY\_ALT](#QSO_Field_CNTY_ALT),  [COMMENT](#QSO_Field_COMMENT),  [COMMENT\_INTL](#QSO_Field_COMMENT_INTL),  [CONT](#QSO_Field_CONT),  [CONTACTED\_OP](#QSO_Field_CONTACTED_OP),  [CONTEST\_ID](#QSO_Field_CONTEST_ID),  [COUNTRY](#QSO_Field_COUNTRY),  [COUNTRY\_INTL](#QSO_Field_COUNTRY_INTL),  [CQZ](#QSO_Field_CQZ),  [CREDIT\_SUBMITTED](#QSO_Field_CREDIT_SUBMITTED),  [CREDIT\_GRANTED](#QSO_Field_CREDIT_GRANTED), \
               [DARC\_DOK](#QSO_Field_DARC_DOK),  [DCL\_QSLRDATE](#QSO_Field_DCL_QSLRDATE),  [DCL\_QSLSDATE](#QSO_Field_DCL_QSLSDATE),  [DCL\_QSL\_RCVD](#QSO_Field_DCL_QSL_RCVD),  [DCL\_QSL\_SENT](#QSO_Field_DCL_QSL_SENT),  [DISTANCE](#QSO_Field_DISTANCE),  [DXCC](#QSO_Field_DXCC), \
               [EMAIL](#QSO_Field_EMAIL),  [EQ\_CALL](#QSO_Field_EQ_CALL),  [EQSL\_AG](#QSO_Field_EQSL_AG),  [EQSL\_QSLRDATE](#QSO_Field_EQSL_QSLRDATE),  [EQSL\_QSLSDATE](#QSO_Field_EQSL_QSLSDATE),  [EQSL\_QSL\_RCVD](#QSO_Field_EQSL_QSL_RCVD),  [EQSL\_QSL\_SENT](#QSO_Field_EQSL_QSL_SENT), \
               [FISTS](#QSO_Field_FISTS),  [FISTS\_CC](#QSO_Field_FISTS_CC),  [FORCE\_INIT](#QSO_Field_FORCE_INIT),  [FREQ](#QSO_Field_FREQ),  [FREQ\_RX](#QSO_Field_FREQ_RX), \
               [GRIDSQUARE](#QSO_Field_GRIDSQUARE),  [GRIDSQUARE\_EXT](#QSO_Field_GRIDSQUARE_EXT),  [GUEST\_OP](#QSO_Field_GUEST_OP), \
               [HAMLOGEU\_QSO\_UPLOAD\_DATE](#QSO_Field_HAMLOGEU_QSO_UPLOAD_DATE),  [HAMLOGEU\_QSO\_UPLOAD\_STATUS](#QSO_Field_HAMLOGEU_QSO_UPLOAD_STATUS),  [HAMQTH\_QSO\_UPLOAD\_DATE](#QSO_Field_HAMQTH_QSO_UPLOAD_DATE),  [HAMQTH\_QSO\_UPLOAD\_STATUS](#QSO_Field_HAMQTH_QSO_UPLOAD_STATUS),  [HRDLOG\_QSO\_UPLOAD\_DATE](#QSO_Field_HRDLOG_QSO_UPLOAD_DATE),  [HRDLOG\_QSO\_UPLOAD\_STATUS](#QSO_Field_HRDLOG_QSO_UPLOAD_STATUS), \
               [IOTA](#QSO_Field_IOTA),  [IOTA\_ISLAND\_ID](#QSO_Field_IOTA_ISLAND_ID),  [ITUZ](#QSO_Field_ITUZ), \
               [K\_INDEX](#QSO_Field_K_INDEX), \
               [LAT](#QSO_Field_LAT),  [LON](#QSO_Field_LON),  [LOTW\_QSLRDATE](#QSO_Field_LOTW_QSLRDATE),  [LOTW\_QSLSDATE](#QSO_Field_LOTW_QSLSDATE),  [LOTW\_QSL\_RCVD](#QSO_Field_LOTW_QSL_RCVD),  [LOTW\_QSL\_SENT](#QSO_Field_LOTW_QSL_SENT), \
               [MAX\_BURSTS](#QSO_Field_MAX_BURSTS),  [MODE](#QSO_Field_MODE),  [MORSE\_KEY\_INFO](#QSO_Field_MORSE_KEY_INFO),  [MORSE\_KEY\_TYPE](#QSO_Field_MORSE_KEY_TYPE),  [MS\_SHOWER](#QSO_Field_MS_SHOWER), \
               MY\_\
               [MY\_ALTITUDE](#QSO_Field_MY_ALTITUDE),  [MY\_ANTENNA](#QSO_Field_MY_ANTENNA),  [MY\_ANTENNA\_INTL](#QSO_Field_MY_ANTENNA),  [MY\_ARRL\_SECT](#QSO_Field_MY_ARRL_SECT), \
               [MY\_CITY](#QSO_Field_MY_CITY),  [MY\_CITY\_INTL](#QSO_Field_MY_CITY_INTL),  [MY\_CNTY](#QSO_Field_MY_CNTY),  [MY\_CNTY\_ALT](#QSO_Field_MY_CNTY_ALT),  [MY\_COUNTRY](#QSO_Field_MY_COUNTRY),  [MY\_COUNTRY\_INTL](#QSO_Field_MY_COUNTRY_INTL),  [MY\_CQ\_ZONE](#QSO_Field_MY_CQ_ZONE), \
               [MY\_DARC\_DOK](#QSO_Field_MY_DARC_DOK),  [MY\_DXCC](#QSO_Field_MY_DXCC), \
               [MY\_FISTS](#QSO_Field_MY_FISTS), \
               [MY\_GRIDSQUARE](#QSO_Field_MY_GRIDSQUARE),  [MY\_GRIDSQUARE\_EXT](#QSO_Field_MY_GRIDSQUARE_EXT), \
               [MY\_IOTA](#QSO_Field_MY_IOTA),  [MY\_IOTA\_ISLAND\_ID](#QSO_Field_MY_IOTA_ISLAND_ID),  [MY\_ITU\_ZONE](#QSO_Field_MY_ITU_ZONE), \
               [MY\_LAT](#QSO_Field_MY_LAT),  [MY\_LON](#QSO_Field_MY_LON), \
               [MY\_MORSE\_KEY\_INFO](#QSO_Field_MY_MORSE_KEY_INFO),  [MY\_MORSE\_KEY\_TYPE](#QSO_Field_MY_MORSE_KEY_TYPE), \
               [MY\_NAME](#QSO_Field_MY_NAME),  [MY\_NAME\_INTL](#QSO_Field_MY_NAME_INTL), \
               [MY\_POSTAL\_CODE](#QSO_Field_MY_POSTAL_CODE),  [MY\_POSTAL\_CODE\_INTL](#QSO_Field_MY_POSTAL_CODE_INTL),  [MY\_POTA\_REF](#QSO_Field_MY_POTA_REF), \
               [MY\_RIG](#QSO_Field_MY_RIG),  [MY\_RIG\_INTL](#QSO_Field_MY_RIG_INTL), \
               [MY\_SIG](#QSO_Field_MY_SIG),  [MY\_SIG\_INTL](#QSO_Field_MY_SIG_INTL),  [MY\_SIG\_INFO](#QSO_Field_MY_SIG_INFO),  [MY\_SIG\_INFO\_INTL](#QSO_Field_MY_SIG_INFO_INTL),  [MY\_SOTA\_REF](#QSO_Field_MY_SOTA_REF),  [MY\_STATE](#QSO_Field_MY_STATE),  [MY\_STREET](#QSO_Field_MY_STREET),  [MY\_STREET\_INTL](#QSO_Field_MY_STREET_INTL), \
               [MY\_USACA\_COUNTIES](#QSO_Field_MY_USACA_COUNTIES), \
               [MY\_VUCC\_GRIDS](#QSO_Field_MY_VUCC_GRIDS), \
               [MY\_WWFF\_REF](#QSO_Field_MY_WWFF_REF), \
               [NAME](#QSO_Field_NAME),  [NAME\_INTL](#QSO_Field_NAME_INTL),  [NOTES](#QSO_Field_NOTES),  [NOTES\_INTL](#QSO_Field_NOTES_INTL),  [NR\_BURSTS](#QSO_Field_NR_BURSTS),  [NR\_PINGS](#QSO_Field_NR_PINGS), \
               [OPERATOR](#QSO_Field_OPERATOR),  [OWNER\_CALLSIGN](#QSO_Field_OWNER_CALLSIGN), \
               [PFX](#QSO_Field_PFX),  [POTA\_REF](#QSO_Field_POTA_REF),  [PRECEDENCE](#QSO_Field_PRECEDENCE),  [PROP\_MODE](#QSO_Field_PROP_MODE),  [PUBLIC\_KEY](#QSO_Field_PUBLIC_KEY), \
               [QRZCOM\_QSO\_DOWNLOAD\_DATE](#QSO_Field_QRZCOM_QSO_DOWNLOAD_DATE),  [QRZCOM\_QSO\_DOWNLOAD\_STATUS](#QSO_Field_QRZCOM_QSO_DOWNLOAD_STATUS),  [QRZCOM\_QSO\_UPLOAD\_DATE](#QSO_Field_QRZCOM_QSO_UPLOAD_DATE),  [QRZCOM\_QSO\_UPLOAD\_STATUS](#QSO_Field_QRZCOM_QSO_UPLOAD_STATUS),  [QSLMSG](#QSO_Field_QSLMSG),  [QSLMSG\_INTL](#QSO_Field_QSLMSG_INTL),  [QSLMSG\_RCVD](#QSO_Field_QSLMSG_RCVD),  [QSLRDATE](#QSO_Field_QSLRDATE),  [QSLSDATE](#QSO_Field_QSLSDATE),  [QSL\_RCVD](#QSO_Field_QSL_RCVD),  [QSL\_RCVD\_VIA](#QSO_Field_QSL_RCVD_VIA),  [QSL\_SENT](#QSO_Field_QSL_SENT),  [QSL\_SENT\_VIA](#QSO_Field_QSL_SENT_VIA),  [QSL\_VIA](#QSO_Field_QSL_VIA),  [QSO\_COMPLETE](#QSO_Field_QSO_COMPLETE),  [QSO\_DATE](#QSO_Field_QSO_DATE),  [QSO\_DATE\_OFF](#QSO_Field_QSO_DATE_OFF),  [QSO\_RANDOM](#QSO_Field_QSO_RANDOM),  [QTH](#QSO_Field_QTH),  [QTH\_INTL](#QSO_Field_QTH_INTL), \
               [REGION](#QSO_Field_REGION),  [RIG](#QSO_Field_RIG),  [RIG\_INTL](#QSO_Field_RIG_INTL),  [RST\_RCVD](#QSO_Field_RST_RCVD),  [RST\_SENT](#QSO_Field_RST_SENT),  [RX\_PWR](#QSO_Field_RX_PWR), \
               [SAT\_MODE](#QSO_Field_SAT_MODE),  [SAT\_NAME](#QSO_Field_SAT_NAME),  [SFI](#QSO_Field_SFI),  [SIG](#QSO_Field_SIG),  [SIG\_INTL](#QSO_Field_SIG_INTL),  [SIG\_INFO](#QSO_Field_SIG_INFO),  [SIG\_INFO\_INTL](#QSO_Field_SIG_INFO_INTL),  [SILENT\_KEY](#QSO_Field_SILENT_KEY),  [SKCC](#QSO_Field_SKCC),  [SOTA\_REF](#QSO_Field_SOTA_REF),  [SRX](#QSO_Field_SRX),  [SRX\_STRING](#QSO_Field_SRX_STRING),  [STATE](#QSO_Field_STATE),  [STATION\_CALLSIGN](#QSO_Field_STATION_CALLSIGN),  [STX](#QSO_Field_STX),  [STX\_STRING](#QSO_Field_STX_STRING),  [SUBMODE](#QSO_Field_SUBMODE),  [SWL](#QSO_Field_SWL), \
               [TEN\_TEN](#QSO_Field_TEN_TEN),  [TIME\_OFF](#QSO_Field_TIME_OFF),  [TIME\_ON](#QSO_Field_TIME_ON),  [TX\_PWR](#QSO_Field_TX_PWR), \
               [UKSMG](#QSO_Field_UKSMG),  [USACA\_COUNTIES](#QSO_Field_USACA_COUNTIES), \
               [VE\_PROV](#QSO_Field_VE_PROV),  [VUCC\_GRIDS](#QSO_Field_VUCC_GRIDS), \
               [WEB](#QSO_Field_WEB),  [WWFF\_REF](#QSO_Field_WWFF_REF)
        2. [Application-defined Fields](#Application_defined_Fields)
        3. [User-defined Fields](#User_defined_Fields)
4. [File Formats](#File_Formats)
    1. [ADI file format](#ADI_File_Format)
    2. [ADX file format](#ADX_File_Format)
5. [ADIF Resources](#ADIF_Resources)
    1. [ADX Schemas](#ADX_Schemas)
    2. [Implementation Notes](#Implementation_Notes)
    3. [Data Files Exported from ADIF Specification Tables](#AdifExports)
    4. [Test QSO Files based on ADIF Specification Tables](#AdifTestQsos)
6. [External Links](#External_Links)

---

## **I. Introduction**

### **I.A. Background**

Ever since software has become a part of amateur radio, there have been as many data formats as there have been ham radio software programmers.  Hams have struggled with converting data among various formats.  In early 1996 KK7A promoted the idea of a standard for exchange of ham data, and an Internet reflector was set up for discussing such a standard.  Ray WF1B and Dennis WN4AZY, publishers of commercial ham radio software, took the best suggestions from this discussion and proposed the Amateur Data Interface Format (ADIF), which Ray introduced as ADIF 1.0 at the 1996 Dayton Hamvention.  Within a year, this standard was adopted by most software publishers.

Starting In 2002, ADIF 2.0.0 initiated a period of upward-compatible expansion during which new data types, formal enumerations, additional fields, and enumeration values were added.

During 2010, the need to support international characters led to this proposal to define a second file format (syntax) that would introduce international [data types](#Data_Types) using [Unicode](#XL_Unicode) encoded with [UTF-8](#XL_UTF8), and that would employ [XML syntax](#XL_W3C_XML).  This second file format, referred to as [ADX](#ADX_File_Format), references the same Data Types, Enumerations, and Fields as are referenced by the original ADIF file format, now referred to as [ADI](#ADI_File_Format).

### **I.B. Development**

If you would like to discuss the specification, request a change, or report errors, please join the [ADIF Developers Group](#XL_ADIF_Development_Group).

The ADIF Developers Group produces the ADIF specification and is open to developers of logging software, web sites, amateur radio applications, and others who have a vested interest in the ADIF standard and who will actively participate in its definition, maintenance, and promotion.  Decisions are made by majority vote in the [ADIF Voting group](#XL_ADIF_Voting_Group), with each application or service represented by exactly one ADIF Voting group member.

### **I.C. Terminology**

- *Export*: Saving data from an application or service into ADIF format.
- *Import*: Loading data in ADIF format into an application or service.

### **I.D. Applicability**

ADIF's purpose is to enable the reliable transfer of amateur radio information from one application or service (“[export](#Terminology_Export)”) via an intermediate form (ADIF) to another application or service (“[import](#Terminology_Import)”).  This is accomplished by defining precise text-based representations for amateur radio information.  These representations can be conveyed in files, over networks, or as web service parameters and results.

- ADIF is not a user interface specification.
- ADIF is not a database schema definition.

It imposes no requirements on any database or user interface employed by any application or service other than when exporting or importing ADIF.

### **1.E. Support of Fields**

Each application or service can decide which fields to support; it is NOT a requirement to support all of them.\
\
There are some dependencies between fields such that a field may be meaningless without another field to set a context.  In this case, it is recommended that if the dependent field is exported, so is the field that it depends on.  An example is:

[STATE](#QSO_Field_STATE) depends on [DXCC](#QSO_Field_DXCC)

So, DXCC can be exported without exporting STATE.  However, if STATE is exported, DXCC should be exported too.\
\
A frequently asked question is "*What ADIF fields must be included to represent a QSO?*".  This decision is beyond the scope of the ADIF specification and is one for application developers to make; however, a suggestion is to represent when the QSO took place, on what band or frequency, the mode, and the [contacted station's](#QSO_Field_CALL) callsign; the fields concerned are:

[QSO\_DATE](#QSO_Field_QSO_DATE), [TIME\_ON](#QSO_Field_TIME_ON), [FREQ](#QSO_Field_FREQ) and/or [BAND](#QSO_Field_BAND), [CALL](#QSO_Field_CALL), [MODE](#QSO_Field_MODE)

### **1.F. Changes from Previous Versions**

The following changes from the previous versions may necessitate application code or data changes:

#### **3.1.8**

- Addition of [Submode](#Submode_Enumeration) JTTY to the [Mode](#Mode_Enumeration) MFSK.
- Addition of new [Contest IDs](#Contest_ID):\
  "*SKCC Straight Key Sprint*", "*SKCC Straight Key Sprint Asia*", "*SKCC Straight Key Sprint Europe*", "*SKCC Weekend Sprintathon*".
- Addition of "WAE" to the ET (European Turkey) row in the [Region](#Region_Enumeration) enumeration.

#### **3.1.7**

- Addition of [Submode](#Submode_Enumeration) FT2 to the [Mode](#Mode_Enumeration) MFSK.
- Addition of [Submode](#Submode_Enumeration) FREEDATA to the [Mode](#Mode_Enumeration) DYNAMIC.
- Addition of [Mode](#Mode_Enumeration) OFDM and its [Submodes](#Submode_Enumeration) RIBBIT\_PIX and RIBBIT\_SMS.

#### **3.1.6**

- Addition of a new QSO Field [EQSL\_AG](#EQSL_AG_Enumeration).
- Additions to the [Mode](#Mode_Enumeration) and [Submode](#Submode_Enumeration) enumerations:
    - Mode FSK with Submodes SCAMP\_FAST, SCAMP\_SLOW, SCAMP\_VSLOW.
    - Mode MTONE with Submodes SCAMP\_OO, SCAMP\_OO\_SLW.
- Addition of new [Contest IDs](#Contest_ID):\
  "*DARC CW Trainee Contest*", "*DARC 10m Contest*", "*DARC Trainee Contest*", "*DARC Hell Contest*", "*DARC Microwave Contest*", "*DARC RTTY Short Contest*", "*DARC UKW Spring Contest*", "*DARC UKW Field Day Contests*", "*DARC VHF-, UHF-, Microwave Contest*", "*DARC Easter Contest*", "*International Naval Contest (INC)*", "*ORARI Banggai DX Contest*", "*ORARI Bekasi Merdeka Contest*", "*ORARI DX Contest*".
- Revisions to KO (Kosovo) in the [Region Enumeration](#Region_Enumeration) reflecting the evolution of its DXCC status.

#### **3.1.5**

- Addition of QSO Fields: [CNTY\_ALT](#QSO_Field_CNTY_ALT), [DCL\_QSLRDATE](#QSO_Field_DCL_QSLRDATE), [DCL\_QSLSDATE](#QSO_Field_DCL_QSLSDATE), [DCL\_QSL\_RCVD](#QSO_Field_DCL_QSL_RCVD), [DCL\_QSL\_SENT](#QSO_Field_DCL_QSL_SENT), [MORSE\_KEY\_INFO](#QSO_Field_MORSE_KEY_INFO), [MORSE\_KEY\_TYPE](#QSO_Field_MORSE_KEY_TYPE), [MY\_CNTY\_ALT](#QSO_Field_MY_CNTY_ALT), [MY\_DARC\_DOK](#QSO_Field_MY_DARC_DOK), [MY\_MORSE\_KEY\_INFO](#QSO_Field_MY_MORSE_KEY_INFO), [MY\_MORSE\_KEY\_TYPE](#QSO_Field_MY_MORSE_KEY_TYPE), [QRZCOM\_QSO\_DOWNLOAD\_DATE](#QSO_Field_QRZCOM_QSO_DOWNLOAD_DATE), [QRZCOM\_QSO\_DOWNLOAD\_STATUS](#QSO_Field_QRZCOM_QSO_DOWNLOAD_STATUS), [QSLMSG\_RCVD](#QSO_Field_QSLMSG_RCVD).
- Changes to the [Primary Administrative Subdivision](#Primary_Administrative_Subdivision) enumeration:
    - Addition of Country Codes [11 (Andaman \& Nicobar Is.)](#Enumeration_Primary_Administrative_Subdivision_11), [70 (Cuba)](#Enumeration_Primary_Administrative_Subdivision_70), [118 (Jan Mayen)](#Enumeration_Primary_Administrative_Subdivision_118), [142 (Lakshadweep Is.)](#Enumeration_Primary_Administrative_Subdivision_142), [259 (Svalbard)](#Enumeration_Primary_Administrative_Subdivision_259), [266 (Norway)](#Enumeration_Primary_Administrative_Subdivision_266), [324 (India)](#Enumeration_Primary_Administrative_Subdivision_324).
    - Changes to Country Codes [21 (Balearic Is.)](#Enumeration_Primary_Administrative_Subdivision_21), [29 (Canary Is.)](#Enumeration_Primary_Administrative_Subdivision_29), [32 (Ceuta \& Melilla)](#Enumeration_Primary_Administrative_Subdivision_32), [50 (Mexico)](#Enumeration_Primary_Administrative_Subdivision_50), [100 (Argentina)](#Enumeration_Primary_Administrative_Subdivision_100), [108 (Brazil)](#Enumeration_Primary_Administrative_Subdivision_108), [112 (Chile)](#Enumeration_Primary_Administrative_Subdivision_112), [132 (Paraguay)](#Enumeration_Primary_Administrative_Subdivision_132), [144 (Uruguay)](#Enumeration_Primary_Administrative_Subdivision_144), [163 (Papua New Guinea)](#Enumeration_Primary_Administrative_Subdivision_163), [170 (New Zealand)](#Enumeration_Primary_Administrative_Subdivision_170), [225 (Sardinia)](#Enumeration_Primary_Administrative_Subdivision_225), [227 (France)](#Enumeration_Primary_Administrative_Subdivision_227), [230 (Germany)](#Enumeration_Primary_Administrative_Subdivision_230), [245 (Ireland)](#Enumeration_Primary_Administrative_Subdivision_245), [263 (Netherlands)](#Enumeration_Primary_Administrative_Subdivision_263), [275 (Romania)](#Enumeration_Primary_Administrative_Subdivision_275), [281 (Spain)](#Enumeration_Primary_Administrative_Subdivision_281), [284 (Sweden)](#Enumeration_Primary_Administrative_Subdivision_284), [375 (Philippines)](#Enumeration_Primary_Administrative_Subdivision_375).
- Changes to the [Region](#Region_Enumeration) enumeration:
    - Correction to AI (African Italy), which now specifies CQ rather than WAE.
- Changes to the [ARRL\_Section](#ARRL_Section_Enumeration) enumeration:
    - Removed the deleted DXCC 134 from the PAC section.
    - Added sections GH, NB, NS, TER.
    - Added "Deletion Date" to sections GTA, MAR, NT.
- Changes to the [Contest ID](#Contest_ID) enumeration:
    - Correction to the CVA-DX-SSB contest description, which specified CW instead of SSB.
    - Addition of new Contest IDs:\
      "*ARI Italian Activity Contest (VHF)*", "*ARI Italian Activity Contest (UHF)*", "*ARI Italian Activity Contest (6m)*", "*ARI Italian Activity Contest (23cm)*", "*ARI Italian Activity Contest (13cm+)*", "*ARI Italian EME Trophy*", "*DARC FT4 Contest*", "*K1USN Slow Speed Open*", "*PCC Pro CW Contest*".
- Addition to the [Mode](#Mode_Enumeration) and [Submode](#Submode_Enumeration) enumerations of submodes FSKH245 and FSKH105.
- Changes to the [VUCC\_GRIDS](#QSO_Field_VUCC_GRIDS) and [MY\_VUCC\_GRIDS](#QSO_Field_MY_VUCC_GRIDS) fields' descriptions to specify six as well as four character locators to bring them into line with the LoTW implementation.
- Changes to the DXCC Entity Names in the [DXCC Entity Code Enumeration](#DXCC_Entity_Code_Enumeration) for DXCC entities 207, 462, 468, 502 \& 518 to realign them with the [ARRL DXCC list (February 2022)](#XL_ARRL_COUNTRY_LISTS_AND_PREFIXES).

#### **3.1.4**

- Addition of new [Data Types](#Data_Types) GridSquareExt, POTARef and POTARefList.
- Addition of new [QSO Fields](#QSO_Fields) GRIDSQUARE\_EXT, HAMLOGEU\_QSO\_UPLOAD\_DATE, HAMLOGEU\_QSO\_UPLOAD\_STATUS, HAMQTH\_QSO\_UPLOAD\_DATE, HAMQTH\_QSO\_UPLOAD\_STATUS, MY\_GRIDSQUARE\_EXT, MY\_POTA\_REF and POTA\_REF.
- Addition of new [Band](#Band_Enumeration) submm.
- Changes to [Mode](#Mode_Enumeration) and [Submode](#Submode_Enumeration) enumerations:
    - Addition of new Submodes FREEDV and M17 to Mode DIGITALVOICE.
- Addition of Prince Edward Island to the [ARRL\_Section](#ARRL_Section_Enumeration) enumeration.
- Changes to the [Contest ID](#Contest_ID) enumeration:
    - Addition of new Contest IDs "*ARRL International Digital Contest*", "*His Majesty The King of Spain CW Contest*", "*His Majesty The King of Spain SSB Contest*" and "*ICWC Medium Speed Test*".
    - Addition of end dates to "*Su Majestad El Rey de España - CW*" and "*Su Majestad El Rey de España - SSB*"".
- Addition of Country Code 386 (Taiwan) to the [Primary Administrative Subdivision](#Primary_Administrative_Subdivision) enumeration.
- Changes to the [Secondary Administrative Subdivision](#Secondary_Administrative_Subdivision) enumeration for Japan DXCC 339.

#### **3.1.3**

- Changes to [Mode](#Mode_Enumeration) and [Submode](#Submode_Enumeration) enumerations:
    - Addition of new Submodes C4FM, DMR, \& DSTAR to Mode DIGITALVOICE and deprecation of C4FM and DSTAR as Modes.
    - Addition of new Mode DYNAMIC and Submodes VARA HF, VARA SATELLITE, VARA FM 1200, \& VARA FM 9600.
- Changes to the [Propagation Mode](#Propagation_Mode_Enumeration) enumeration:
    - Addition of GWAVE and LOS.
    - Addition of a section after the table showing examples of representing VHF voice communications using the MODE, SUBMODE and PROP\_MODE fields.
- Changes to the [Primary Administrative Subdivision](#Primary_Administrative_Subdivision) enumeration:
    - Addition of a Primary Administrative Subdivision for [China](#Enumeration_Primary_Administrative_Subdivision_318).
    - Addition of Sejong and Special Island to the Primary Administrative Subdivision for [Korea](#Enumeration_Primary_Administrative_Subdivision_137).
    - Correction to the Code for Skåne län in the Primary Administrative Subdivision for [Sweden](#Enumeration_Primary_Administrative_Subdivision_284).
    - Correction to ITU Zone for [Minnesota](#Enumeration_Primary_Administrative_Subdivision_291).
- Addition of Spanish DMEs to the [Secondary Administrative Subdivision](#Secondary_Administrative_Subdivision) enumeration.
- Changes to the to the [Contest ID](#Contest_ID) enumeration:
    - Addition of *K1USN Slow Speed Test*, *Winter Field Day*, and *Vermont QSO Party*.
    - Addition of an end date for *SPAR Winter Field Day*.
- Addition of [QSO Fields](#QSO_Fields) MY\_ARRL\_SECT, WWFF\_REF, MY\_WWFF\_REF and [Data Type](#Data_Types) WWFFRef.

#### **3.1.2**

- Addition of new [Submodes](#Submode_Enumeration) to [Modes](#Mode_Enumeration) DOMINO, HELL, MFSK, PSK, THOR, THRB, \& TOR.
- Changes to the [Band](#Band_Enumeration) enumeration for the 2.5mm and 2mm bands.
- Correction to the DXCC for Maine in the [ARRL\_Section](#ARRL_Section_Enumeration) enumeration.
- Addition of [Submode](#Submode_Enumeration) Q65 to [Mode](#Mode_Enumeration) MFSK.

#### **3.1.1**

- Addition of the FST4 submode to the MFSK mode in the [Mode](#Mode_Enumeration) and [Submode](#Submode_Enumeration) Enumerations.
- Addition of the 5m and 8m bands to the [Band](#Band_Enumeration) Enumeration.
- Addition of ARRL-10-GHZ and WW-DIGI to the [Contest-ID](#Contest_ID) Enumeration.

---

## **II.** <a id="Policies"></a>**Policies**

### **II.A.** <a id="Upward_Compatibility"></a>**Upward Compatibility**

From one version of ADIF to the next, Data Types, Enumerations, Fields, and Formats shall be upwardly compatible, meaning that an [ADIF file](#File_Formats) compliant with ADIF version N will comply with any future ADIF version M where M\>N.

### **II.B.** <a id="Deprecation"></a>**Deprecation**

Deprecated [fields](#Fields) and [enumeration values](#legal_values) shall be accepted when importing an [ADIF file](#File_Formats), but shall not be emitted when exporting an ADIF file.  Deprecated items in this specification are characterized as "Import-only".

### **II.C.** <a id="Deletion"></a>**Deletion**

Deleted [enumeration values](#legal_values) are those that are only valid for QSOs that occurred within a specified time range in the past.  They shall only be accepted when importing QSOs that occurred within that time range, and shall only be emitted when exporting QSOs that occurred within that time range.

---

## **III.** <a id="Data_Types_Enumerations_and_Fields"></a>**Data Types, Enumerations, and Fields**

### **III.A.** <a id="Data_Types"></a>**Data Types**

Data Types and Data Type Indicators are case insensitive.  Individual Field definitions may impose additional restrictions on Data Types.

| **Data Type Name** | <a id="Data_Type_Indicator"></a>**Data Type Indicator** | **Description** (all numbers are radix 10) |
| :--- | :--- | :--- |
| <a id="AwardList"></a>AwardList [import-only](#Deprecation) |  | a comma-delimited list of members of the [Award](#Award_Enumeration) enumeration |
| <a id="CreditList"></a>CreditList |  | a comma-delimited list where each list item is either:<br>A member of the [Credit](#Credit_Enumeration) enumeration.<br>A member of the [Credit](#Credit_Enumeration) enumeration followed by a colon and an ampersand-delimited list of members of the [QSL\_Medium](#QSLMedium_Enumeration) enumeration.<br>For example `IOTA,WAS:LOTW&CARD,DXCC:CARD` |
| <a id="SponsoredAwardList"></a>SponsoredAwardList |  | a comma-delimited list of members of the [Sponsored\_Award](#SponsoredAward_Enumeration) enumeration |
| <a id="Boolean"></a>Boolean | B | if True, the single [ASCII](#XL_ASCII) character Y or y<br>if False, the single [ASCII](#XL_ASCII) character N or n |
| <a id="Digit"></a>Digit |  | an [ASCII](#XL_ASCII) character whose code lies in the range of 48 through 57, inclusive |
| <a id="Integer"></a>Integer |  | a sequence of one or more [Digits](#Digit) representing a decimal integer, optionally preceded by a minus sign ([ASCII](#XL_ASCII) code 45).  Leading zeroes are allowed. |
| <a id="Number"></a>Number | N | a sequence of one or more [Digits](#Digit) representing a decimal number, optionally preceded by a minus sign ([ASCII](#XL_ASCII) code 45) and optionally including a single decimal point  ([ASCII](#XL_ASCII)  code 46) |
| <a id="PositiveInteger"></a>PositiveInteger |  | an unsigned sequence of one or more [Digits](#Digit) representing a decimal integer that has a value greater than 0.  Leading zeroes are allowed. |
| <a id="Character"></a>Character |  | an [ASCII](#XL_ASCII) character whose code lies in the range of 32 through 126, inclusive |
| <a id="IntlCharacter"></a>IntlCharacter |  | a [Unicode](#XL_Unicode) character (encoded with [UTF-8](#XL_UTF8)) excluding line break CR (code 13) and LF (code 10) characters |
| <a id="Date"></a>Date | D | 8 [Digits](#Digit) representing a UTC date in YYYYMMDD format, where<br>YYYY is a 4-[Digit](#Digit) year specifier, where 1930 \<= YYYY<br>MM is a 2-[Digit](#Digit) month specifier, where 1 \<= MM \<= 12 \[use leading zeroes\]<br>DD is a 2-[Digit](#Digit) day specifier, where 1 \<= DD \<= DaysInMonth(MM)  \[use leading zeroes\] |
| <a id="Time"></a>Time | T | 6 [Digits](#Digit) representing a UTC time in HHMMSS format or 4 [Digits](#Digit) representing a time in HHMM format, where<br>HH is a 2-[Digit](#Digit) hour specifier, where 0 \<= HH \<= 23  \[use leading zeroes\]<br>MM is a 2-[Digit](#Digit) minute specifier, where 0 \<= MM \<= 59  \[use leading zeroes\]<br>SS is a 2-[Digit](#Digit) second specifier, where 0 \<= SS \<= 59  \[use leading zeroes\] |
| <a id="IOTARefNo"></a>IOTARefNo |  | [IOTA](#XL_RSGB_IOTA) designator, in format CC-XXX, where<br>CC is a member of the [Continent](#Continent_Enumeration) enumeration<br>XXX is the island group designator, where 1 \<= XXX \<= 999  \[use leading zeroes\] |
| <a id="String"></a>String | S | a sequence of [Characters](#Character) |
| <a id="IntlString"></a>IntlString | I | a sequence of [International Characters](#IntlCharacter).  **Fields of type IntlString must only be used in** [**ADX files**](#ADX_File_Format) |
| <a id="MultilineString"></a>MultilineString | M | a sequence of [Characters](#Character) and line-breaks, where a line break is an [ASCII](#XL_ASCII) CR (code 13) followed immediately by an [ASCII](#XL_ASCII) LF (code 10) |
| <a id="IntlMultilineString"></a>IntlMultilineString | G | a sequence of [International Characters](#IntlCharacter) and line breaks.  **Fields of type IntlMultilineString must only be used in** [**ADX files**](#ADX_File_Format) |
| <a id="Enumeration"></a>Enumeration | E | an explicit list of <a id="legal_values"></a>legal case-insensitive values represented in [ASCII](#XL_ASCII) set forth in set notation, e.g. {A, B, C, D}, or defined in a table, from which a single value may be selected. |
| <a id="GridSquare"></a>GridSquare |  | a case-insensitive 2-character, 4-character, 6-character, or 8-character [Maidenhead locator](#Maidenhead_Locator). <br><br>Specific fields impose additional restrictions on the number of characters; see the field descriptions for the allowed numbers of characters. |
| <a id="GridSquareExt"></a>GridSquareExt |  | For a 10-character [Maidenhead locator](#Maidenhead_Locator), contains characters 9 and 10.<br>For a 12-character [Maidenhead locator](#Maidenhead_Locator), contains characters 9, 10, 11 and 12.<br><br>Characters 9 and 10 are case-insensitive ASCII letters in the range A-X.  Characters 11 and 12 are [Digits](#Digit) in the range 0-9. |
| <a id="GridSquareList"></a>GridSquareList |  | a comma-delimited list of [GridSquare](#GridSquare) items |
| <a id="Location"></a>Location | L | a sequence of 11 characters representing a latitude or longitude in XDDD MM.MMM format, where<br>X is a directional [Character](#Character) from the set {E, W, N, S}<br>DDD is a 3-[Digit](#Digit) degrees specifier, where 0 \<= DDD \<= 180 \[use leading zeroes\]<br>There is a single space character in between DDD and MM.MMM<br>MM.MMM is an unsigned [Number](#Number) minutes specifier with its decimal point in the third position, where 00.000 \<= MM.MMM \<= 59.999  \[use leading and trailing zeroes\] |
| <a id="POTARef"></a>POTARef |  | a sequence of case-insensitive [Characters](#Character) representing a [Parks on the Air](#XL_POTA) park reference in the form xxxx-nnnnn\[@yyyyyy\] comprising 6 to 17 characters where:<br>*xxxx* is the POTA national program and is 1 to 4 characters in length, typically the default callsign prefix of the national program (rather than the DX entity)<br>*nnnnn* represents the unique number within the national program and is either 4 or 5 characters in length (use the exact format listed on the POTA website)<br>*yyyyyy* \*\*Optional\*\* is the 4 to 6 character [ISO 3166-2 code](#XL_ISO_3166_2) to differentiate which state/province/prefecture/primary administration location the contact represents, in the case that the park reference spans more than one location (such as a trail).<br>Examples of the POTARef Data Type:<br>Reference Location K-5033 Golden Hill State Forest K-10000 5-digit park numbers are reserved for future use VE-5082@CA-AB The Great Trail of Canada (the Canadian Trailway) National Scenic Trail, within Alberta, Canada 8P-0012 Chancery Lane Swamp National Park VK-0556 Pieman River State Reserve K-4562@US-CA Pacific Crest Trail, within California, USA<br>  <br><br>Additional Notes on POTARef:<br>A browsable and searchable [list of all park references](#XL_POTA_PARK_REFERENCES) is available.<br>A [complete CSV file](#XL_POTA_PARK_REFERENCES_CSV) is available (generated nightly).<br>For more information, visit the [Parks on the Air documentation](#XL_POTA_DOCUMENTATION) website. |
| <a id="POTARefList"></a>POTARefList |  | a comma-delimited list of one or more [POTARef](#POTARef) items. |
| <a id="SecondarySubdivisionList"></a>SecondarySubdivisionList |  | a colon-delimited list of two or more members of the [Secondary\_Administrative\_Subdivision](#Secondary_Administrative_Subdivision) enumeration.  E.g.:<br><br>`MA,Franklin:MA,Hampshire` |
| <a id="SecondaryAdministrativeSubdivisionListAlt"></a>Secondary<br>Administrative<br>SubdivisionListAlt |  | a semicolon (;) delimited, unordered list of one or more members of a [Secondary\_Administrative\_Subdivision\_Alt](#Secondary_Administrative_Subdivision_Alt) enumeration in the form:<br>`enumeration-name:enumeration-code`<br><br>Where there is more than one locality represented by the enumeration-code, they are separated by slash (/) characters.  Only one of each `enumeration-name` valid for the DXCC entity concerned can appear in the list.<br><br>Examples:<br>`<CNTY_ALT:28>NZ_Regions:Hawkes Bay/Wairoa <MY_CNTY_ALT:52>NZ_Islands:North Island;NZ_Regions:Hawkes Bay/Wairoa `<br>The first example shows the enumeration-name `NZ_Regions` with the region `Hawkes Bay` and the district `Wairoa`.<br><br>For the purposes of illustration, the second example includes a non-existent subdivision with two available enumeration-codes, `NZ_Islands:North Island` and `NZ_Islands:South Island`.<br>The example shows:<br>the enumeration-name `NZ_Islands` with the island `North Island`<br>the enumeration-name `NZ_Regions` with the region `Hawkes Bay` and the district `Wairoa` |
| <a id="SOTARef"></a>SOTARef |  | a sequence of [Characters](#Character) representing an [International SOTA Reference](#XL_SOTA_General_Rules).  The sequence comprises:<br>an ITU prefix<br>if applicable, a SOTA subdivision<br>a / Character<br>a SOTA Reference Number<br>Examples:<br>`W2/WE-003 G/LD-003` |
| <a id="WWFFRef"></a>WWFFRef |  | a sequence of case-insensitive [Characters](#Character) representing an [International WWFF (World Wildlife Flora \& Fauna)](#XL_WWFF) reference in the form xxFF-nnnn comprising 8 to 11 characters where:<br>xx is the WWFF national program and is 1 to 4 characters in length.<br>FF- is two F characters followed by a dash character.<br>nnnn represents the unique number within the national program and is 4 characters in length with leading zeros.<br>Examples:<br>`KFF-4655 3DAFF-0002` |

#### **III.A.1** <a id="Maidenhead_Locator"></a>**Maidenhead Locators**

The following definition applies to the encoding of Maidenhead Locators within ADIF (abbreviated in this section to "locators").  Applications implementing variations of the encoding described here must make any necessary conversions when importing locators from ADIF or exporting locators to ADIF.\
\
Locators are based on WGS-84.  For the purposes of ADIF, they comprise between 1 and 6 pairs of characters.\
The first character in each pair encodes longitude, increasing in an easterly direction.  The second character in a pair encodes latitude, increasing in a northerly direction.\
The second and subsequent pairs of characters subdivide the area defined by the respective previous pair of characters.

| **Character<br>Position** | **Range**<br>(case-insensitive) | **Span** | **Dimension** |
| :---: | :---: | :---: | :---: |
| 1 | A-R | 20 degrees | Longitude |
| 2 | A-R | 10 degrees | Latitude |
| 3 | 0-9 | 2 degrees | Longitude |
| 4 | 0-9 | 1 degree | Latitude |
| 5 | A-X | 5 minutes | Longitude |
| 6 | A-X | 2.5 minutes | Latitude |
| 7 | 0-9 | 30 seconds | Longitude |
| 8 | 0-9 | 15 seconds | Latitude |
| 9 | A-X | 1.25 seconds | Longitude |
| 10 | A-X | 0.625 seconds | Latitude |
| 11 | 0-9 | 0.125 seconds | Longitude |
| 12 | 0-9 | 0.0625 seconds | Latitude |

**Characters 1 \& 2:** Two ASCII case-insensitive letters with each letter in the range A-R.\
A letter 'A' as the first letter in the pair represents an area spanning 20 degrees of longitude in an easterly direction and starts at longitude 180 degrees.  Each subsequent first letter (B, C, …) represents the start of an area 20 degrees farther eastwards.\
A letter 'A' as the second letter in the pair represents an area spanning 10 degrees of latitude in a northerly direction and starts at latitude 90 degrees south.  Each subsequent first letter (B, C, …) represents the start of an area 10 degrees farther northwards.\
\
**Characters 3 \& 4:** Two ASCII digits with each digit in the range 0-9.\
A digit 0 as the first digit in the pair represents the start of an area spanning 2 degrees of longitude, subdividing the area given by character 1 into a 2-degree area.  Each subsequent digit (1, 2, …) represents the start of an area 2 degrees farther eastwards.\
A digit 0 as the second digit in the pair represents the start of an area spanning 1 degree of latitude, subdividing the area given by character 2 into a 1-degree area.  Each subsequent digit (1, 2, …) represents the start of an area 1 degree farther northwards.\
\
**Characters 5 \& 6:** Two ASCII case-insensitive letters with each letter in the range A-X.\
In a similar way to characters 3 \& 4, these characters subdivide the area given by characters 3 \& 4 into areas that are 5 minutes of longitude and 2.5 minutes of latitude.\
\
**Characters 7 \& 8:** Two ASCII digits with each digit in the range 0-9.\
In a similar way to characters 5 \& 6, these characters subdivide the area given by characters 5 \& 6 into areas that are 30 seconds of longitude and 15 seconds of latitude.\
\
**Characters 9 \& 10:** Two ASCII case-insensitive letters with each letter in the range A-X.\
In a similar way to characters 7 \& 8, these characters subdivide the area given by characters 7 \& 8 into areas that are 1.25 seconds of longitude and 0.625 seconds of latitude.\
\
**Characters 11 \& 12:** Two ASCII digits with each digit in the range 0-9.\
In a similar way to characters 9 \& 10, these characters subdivide the area given by characters 9 \& 10 into areas that are 0.125 seconds of longitude and 0.0625 seconds of latitude.\
\
The mapping of locators onto ADIF fields depends on their length and purpose.  An example of a 10-character locator is FN01MH42BQ.

- The [GRIDSQUARE](#QSO_Field_GRIDSQUARE) and [MY\_GRIDSQUARE](#QSO_Field_MY_GRIDSQUARE) fields can contain between 1 and 4 pairs of characters.  For example:\
  `<GRIDSQUARE:4>FN01`\
  `<GRIDSQUARE:8>FN01MH42`\
- The additional pair of characters in 10-character locators or the additional 2 pairs of characters in 12-character locators must be stored as appropriate in the [GRIDSQUARE\_EXT](#QSO_Field_GRIDSQUARE_EXT) and [MY\_GRIDSQUARE\_EXT](#QSO_Field_MY_GRIDSQUARE_EXT) fields.  For example:\
  `<GRIDSQUARE:8>FN01MH42 <GRIDSQUARE_EXT:2>BQ`\
- Where there is a requirement to store two adjacent 4-character or 6-character locators or four adjacent 4-character or 6-character locators, these must be stored as appropriate in the [VUCC\_GRIDS](#QSO_Field_VUCC_GRIDS) or [MY\_VUCC\_GRIDS](#QSO_Field_MY_VUCC_GRIDS) fields.  *Note that only 4-character or 6-character locators are allowed in these two fields.*   For example:\
  `<VUCC_GRIDS:19>EM98,FM08,EM97,FM07`

| EM98 | FM08 |
| :--- | :--- |
| EM97 | FM07 |

- \
  `<MY_VUCC_GRIDS:13>IO83UG,IO83UF`

| IO83UG |
| :--- |
| IO83UF |

If both [GRIDSQUARE](#QSO_Field_GRIDSQUARE) and [VUCC\_GRIDS](#QSO_Field_VUCC_GRIDS) are exported in a QSO record, the locator in [GRIDSQUARE](#QSO_Field_GRIDSQUARE) should be consistent with the locators in [VUCC\_GRIDS](#QSO_Field_VUCC_GRIDS).  Similarly, [MY\_GRIDSQUARE](#QSO_Field_MY_GRIDSQUARE) should be consistent with [MY\_VUCC\_GRIDS](#QSO_Field_MY_VUCC_GRIDS).\
\
For example, the following is consistent because the locators in [VUCC\_GRIDS](#QSO_Field_VUCC_GRIDS) have four characters and the first four characters in [GRIDSQUARE](#QSO_Field_GRIDSQUARE) are the same as those in one of the locators in [VUCC\_GRIDS](#QSO_Field_VUCC_GRIDS):\
`<MY_GRID_SQUARE:6>EM97AB <VUCC_GRIDS:19>EM98,FM08,EM97,FM07`

### **III.B.** <a id="Enumerations"></a>**Enumerations**

Enumeration values are case insensitive.

#### **III.B.1.** <a id="ANT_PATH_Enumeration"></a>**Ant Path Enumeration**

| **Abbreviation** | **Meaning** |
| :--- | :--- |
| G | grayline |
| O | other |
| S | short path |
| L | long path |

#### **III.B.2.** <a id="ARRL_Section_Enumeration"></a>[**ARRL Section Enumeration**](#XL_ARRL_Section_Abbreviations)

| **Abbreviation** | **Section Name** | [**DXCC Entity Code**](#DXCC_Entity_Code_Enumeration) | **From Date** | **Deleted Date** |
| :--- | :--- | :--- | :--- | :--- |
| AL | Alabama | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| AK | Alaska | [6](#DXCC_Entity_Code_Enumeration_6) |  |  |
| AB | Alberta | [1](#DXCC_Entity_Code_Enumeration_1) |  |  |
| AR | Arkansas | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| AZ | Arizona | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| BC | British Columbia | [1](#DXCC_Entity_Code_Enumeration_1) |  |  |
| CO | Colorado | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| CT | Connecticut | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| DE | Delaware | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| EB | East Bay | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| EMA | Eastern Massachusetts | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| ENY | Eastern New York | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| EPA | Eastern Pennsylvania | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| EWA | Eastern Washington | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| GA | Georgia | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| GH | Golden Horseshoe | [1](#DXCC_Entity_Code_Enumeration_1) | 2023/01/01 |  |
| GTA | Greater Toronto Area<br>(replaced by GH) | [1](#DXCC_Entity_Code_Enumeration_1) | 2012/09/01 | 2023/01/01 |
| ID | Idaho | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| IL | Illinois | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| IN | Indiana | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| IA | Iowa | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| KS | Kansas | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| KY | Kentucky | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| LAX | Los Angeles | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| LA | Louisiana | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| ME | Maine | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| MB | Manitoba | [1](#DXCC_Entity_Code_Enumeration_1) |  |  |
| MAR | Maritime<br>(replaced by NB and NS) | [1](#DXCC_Entity_Code_Enumeration_1) |  | 2023/01/01 |
| MDC | Maryland-DC | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| MI | Michigan | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| MN | Minnesota | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| MS | Mississippi | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| MO | Missouri | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| MT | Montana | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| NE | Nebraska | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| NV | Nevada | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| NB | New Brunswick | [1](#DXCC_Entity_Code_Enumeration_1) | 2023/01/01 |  |
| NH | New Hampshire | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| NM | New Mexico | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| NLI | New York City-Long Island | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| NL | Newfoundland/Labrador | [1](#DXCC_Entity_Code_Enumeration_1) |  |  |
| NC | North Carolina | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| ND | North Dakota | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| NTX | North Texas | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| NFL | Northern Florida | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| NNJ | Northern New Jersey | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| NNY | Northern New York | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| NT | Northwest Territories/Yukon/Nunavut<br>(replaced by TER) | [1](#DXCC_Entity_Code_Enumeration_1) | 2003/11/01 | 2023/01/01 |
| NWT | Northwest Territories/Yukon/Nunavut<br>(replaced by NT) | [1](#DXCC_Entity_Code_Enumeration_1) |  | 2003/11/01 |
| NS | Nova Scotia | [1](#DXCC_Entity_Code_Enumeration_1) | 2023/01/01 |  |
| OH | Ohio | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| OK | Oklahoma | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| ON | Ontario<br>(replaced by GTA, ONE, ONN, and ONS) | [1](#DXCC_Entity_Code_Enumeration_1) |  | 2012/09/01 |
| ONE | Ontario East | [1](#DXCC_Entity_Code_Enumeration_1) | 2012/09/01 |  |
| ONN | Ontario North | [1](#DXCC_Entity_Code_Enumeration_1) | 2012/09/01 |  |
| ONS | Ontario South | [1](#DXCC_Entity_Code_Enumeration_1) | 2012/09/01 |  |
| ORG | Orange | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| OR | Oregon | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| PAC | Pacific | [9](#DXCC_Entity_Code_Enumeration_9), [20](#DXCC_Entity_Code_Enumeration_20), [103](#DXCC_Entity_Code_Enumeration_103), [110](#DXCC_Entity_Code_Enumeration_110), [123](#DXCC_Entity_Code_Enumeration_123), [138](#DXCC_Entity_Code_Enumeration_138), [166](#DXCC_Entity_Code_Enumeration_166), [174](#DXCC_Entity_Code_Enumeration_174), [197](#DXCC_Entity_Code_Enumeration_197), [297](#DXCC_Entity_Code_Enumeration_297), [515](#DXCC_Entity_Code_Enumeration_515) |  |  |
| PE | Prince Edward Island | [1](#DXCC_Entity_Code_Enumeration_1) | 2020/04/01 |  |
| PR | Puerto Rico | [43](#DXCC_Entity_Code_Enumeration_43), [202](#DXCC_Entity_Code_Enumeration_202) |  |  |
| QC | Quebec | [1](#DXCC_Entity_Code_Enumeration_1) |  |  |
| RI | Rhode Island | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| SV | Sacramento Valley | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| SDG | San Diego | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| SF | San Francisco | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| SJV | San Joaquin Valley | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| SB | Santa Barbara | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| SCV | Santa Clara Valley | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| SK | Saskatchewan | [1](#DXCC_Entity_Code_Enumeration_1) |  |  |
| SC | South Carolina | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| SD | South Dakota | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| STX | South Texas | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| SFL | Southern Florida | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| SNJ | Southern New Jersey | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| TN | Tennessee | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| TER | Territories | [1](#DXCC_Entity_Code_Enumeration_1) | 2023/01/01 |  |
| VI | US Virgin Islands | [105](#DXCC_Entity_Code_Enumeration_105), [182](#DXCC_Entity_Code_Enumeration_182), [285](#DXCC_Entity_Code_Enumeration_285) |  |  |
| UT | Utah | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| VT | Vermont | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| VA | Virginia | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| WCF | West Central Florida | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| WTX | West Texas | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| WV | West Virginia | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| WMA | Western Massachusetts | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| WNY | Western New York | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| WPA | Western Pennsylvania | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| WWA | Western Washington | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| WI | Wisconsin | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |
| WY | Wyoming | [291](#DXCC_Entity_Code_Enumeration_291) |  |  |

#### **III.B.3.** <a id="Award_Enumeration"></a>**Award Enumeration (**[**import-only**](#Deprecation)**)**

| **Award** |
| :--- |
| AJA  ([import-only](#Deprecation)) |
| CQDX  ([import-only](#Deprecation)) |
| CQDXFIELD  ([import-only](#Deprecation)) |
| CQWAZ\_MIXED  ([import-only](#Deprecation)) |
| CQWAZ\_CW  ([import-only](#Deprecation)) |
| CQWAZ\_PHONE  ([import-only](#Deprecation)) |
| CQWAZ\_RTTY  ([import-only](#Deprecation)) |
| CQWAZ\_160m  ([import-only](#Deprecation)) |
| CQWPX  ([import-only](#Deprecation)) |
| DARC\_DOK  ([import-only](#Deprecation)) |
| DXCC  ([import-only](#Deprecation)) |
| DXCC\_MIXED  ([import-only](#Deprecation)) |
| DXCC\_CW  ([import-only](#Deprecation)) |
| DXCC\_PHONE  ([import-only](#Deprecation)) |
| DXCC\_RTTY  ([import-only](#Deprecation)) |
| IOTA  ([import-only](#Deprecation)) |
| JCC  ([import-only](#Deprecation)) |
| JCG  ([import-only](#Deprecation)) |
| MARATHON  ([import-only](#Deprecation)) |
| RDA  ([import-only](#Deprecation)) |
| WAB  ([import-only](#Deprecation)) |
| WAC  ([import-only](#Deprecation)) |
| WAE  ([import-only](#Deprecation)) |
| WAIP  ([import-only](#Deprecation)) |
| WAJA  ([import-only](#Deprecation)) |
| WAS  ([import-only](#Deprecation)) |
| WAZ  ([import-only](#Deprecation)) |
| USACA  ([import-only](#Deprecation)) |
| VUCC  ([import-only](#Deprecation)) |

#### **III.B.4.** <a id="Band_Enumeration"></a>**Band Enumeration**

| **Band** | **Lower Freq (MHz)** | **Upper Freq (MHz)** |
| ---: | ---: | ---: |
| 2190m | .1357 | .1378 |
| 630m | .472 | .479 |
| 560m | .501 | .504 |
| 160m | 1.8 | 2.0 |
| 80m | 3.5 | 4.0 |
| 60m | 5.06 | 5.45 |
| 40m | 7.0 | 7.3 |
| 30m | 10.1 | 10.15 |
| 20m | 14.0 | 14.35 |
| 17m | 18.068 | 18.168 |
| 15m | 21.0 | 21.45 |
| 12m | 24.890 | 24.99 |
| 10m | 28.0 | 29.7 |
| 8m | 40 | 45 |
| 6m | 50 | 54 |
| 5m | 54.000001 | 69.9 |
| 4m | 70 | 71 |
| 2m | 144 | 148 |
| 1.25m | 222 | 225 |
| 70cm | 420 | 450 |
| 33cm | 902 | 928 |
| 23cm | 1240 | 1300 |
| 13cm | 2300 | 2450 |
| 9cm | 3300 | 3500 |
| 6cm | 5650 | 5925 |
| 3cm | 10000 | 10500 |
| 1.25cm | 24000 | 24250 |
| 6mm | 47000 | 47200 |
| 4mm | 75500 | 81000 |
| 2.5mm | 119980 | 123000 |
| 2mm | 134000 | 149000 |
| 1mm | 241000 | 250000 |
| submm | 300000 | 7500000 |

#### **III.B.5.** <a id="Contest_ID"></a>**Contest ID Enumeration**

| **Contest-ID** | **Description** |
| :--- | :--- |
| 070-160M-SPRINT | PODXS Great Pumpkin Sprint |
| 070-3-DAY | PODXS Three Day Weekend |
| 070-31-FLAVORS | PODXS 31 Flavors |
| 070-40M-SPRINT | PODXS 40m Firecracker Sprint |
| 070-80M-SPRINT | PODXS 80m Jay Hudak Memorial Sprint |
| 070-PSKFEST | PODXS PSKFest |
| 070-ST-PATS-DAY | PODXS St. Patricks Day |
| 070-VALENTINE-SPRINT | PODXS Valentine Sprint |
| 10-RTTY | [Ten-Meter RTTY Contest (2011 onwards)](#XL_RTTYCONTESTING_COM) |
| 1010-OPEN-SEASON | [Open Season Ten Meter QSO Party](#XL_OPEN_SEASON_TEN_METER_QSO_PARTY) |
| 7QP | 7th-Area QSO Party |
| AL-QSO-PARTY | Alabama QSO Party |
| ALL-ASIAN-DX-CW | JARL All Asian DX Contest (CW) |
| ALL-ASIAN-DX-PHONE | JARL All Asian DX Contest (PHONE) |
| ANARTS-RTTY | ANARTS WW RTTY |
| ANATOLIAN-RTTY | Anatolian WW RTTY |
| AP-SPRINT | Asia - Pacific Sprint |
| AR-QSO-PARTY | Arkansas QSO Party |
| ARI-DX | [ARI](#XL_ARI) DX Contest |
| ARI-EME | [ARI](#XL_ARI) Italian EME Trophy |
| ARI-IAC-13CM | [ARI](#XL_ARI) Italian Activity Contest (13cm+) |
| ARI-IAC-23CM | [ARI](#XL_ARI) Italian Activity Contest (23cm) |
| ARI-IAC-6M | [ARI](#XL_ARI) Italian Activity Contest (6m) |
| ARI-IAC-UHF | [ARI](#XL_ARI) Italian Activity Contest (UHF) |
| ARI-IAC-VHF | [ARI](#XL_ARI) Italian Activity Contest (VHF) |
| ARRL-10 | ARRL 10 Meter Contest |
| ARRL-10-GHZ | [ARRL 10 GHz and Up Contest](#XL_ARRL_Contests) |
| ARRL-160 | ARRL 160 Meter Contest |
| ARRL-222 | [ARRL 222 MHz and Up Distance Contest](#XL_ARRL_Contests) |
| ARRL-DIGI | [ARRL International Digital Contest](#XL_ARRL_Contests) |
| ARRL-DX-CW | ARRL International DX Contest (CW) |
| ARRL-DX-SSB | ARRL International DX Contest (Phone) |
| ARRL-EME | [ARRL EME contest](#XL_ARRL_EME_Contest) |
| ARRL-FIELD-DAY | ARRL Field Day |
| ARRL-RR-CW | [ARRL Rookie Roundup (CW)](http://www.arrl.org/rookie-roundup) |
| ARRL-RR-RTTY | [ARRL Rookie Roundup (RTTY)](http://www.arrl.org/rookie-roundup) |
| ARRL-RR-SSB | [ARRL Rookie Roundup (Phone)](http://www.arrl.org/rookie-roundup) |
| ARRL-RTTY | ARRL RTTY Round-Up |
| ARRL-SCR | [ARRL School Club Roundup](http://www.arrl.org/school-club-roundup) |
| ARRL-SS-CW | ARRL November Sweepstakes (CW) |
| ARRL-SS-SSB | ARRL November Sweepstakes (Phone) |
| ARRL-UHF-AUG | ARRL August UHF Contest |
| ARRL-VHF-JAN | ARRL January VHF Sweepstakes |
| ARRL-VHF-JUN | ARRL June VHF QSO Party |
| ARRL-VHF-SEP | ARRL September VHF QSO Party |
| AZ-QSO-PARTY | Arizona QSO Party |
| BANGGAI-DX | [ORARI Banggai DX Contest](#XL_ORARI_Banggai_DX_Contest) |
| BARTG-RTTY | BARTG Spring RTTY Contest |
| BARTG-SPRINT | BARTG Sprint Contest |
| BC-QSO-PARTY | British Columbia QSO Party |
| BEKASI-MERDEKA-CONTEST | [ORARI Bekasi Merdeka Contest](#XL_ORARI_Bekasi_Merdeka_Contest) |
| CA-QSO-PARTY | California QSO Party |
| CIS-DX | CIS DX Contest |
| CO-QSO-PARTY | Colorado QSO Party |
| CQ-160-CW | CQ WW 160 Meter DX Contest (CW) |
| CQ-160-SSB | CQ WW 160 Meter DX Contest (SSB) |
| CQ-M | CQ-M International DX Contest |
| CQ-VHF | CQ World-Wide VHF Contest |
| CQ-WPX-CW | CQ WW WPX Contest (CW) |
| CQ-WPX-RTTY | CQ/RJ WW RTTY WPX Contest |
| CQ-WPX-SSB | CQ WW WPX Contest (SSB) |
| CQ-WW-CW | CQ WW DX Contest (CW) |
| CQ-WW-RTTY | CQ/RJ WW RTTY DX Contest |
| CQ-WW-SSB | CQ WW DX Contest (SSB) |
| CT-QSO-PARTY | Connecticut QSO Party |
| CVA-DX-CW | [Concurso Verde e Amarelo DX CW Contest](#XL_CVA_DX) |
| CVA-DX-SSB | [Concurso Verde e Amarelo DX CW Contest](#XL_CVA_DX) |
| CWOPS-CW-OPEN | [CWops](#XL_CWOPS) CW Open Competition |
| CWOPS-CWT | [CWops](#XL_CWOPS) Mini-CWT Test |
| DARC-10 | [DARC](#XL_DARC) 10m Contest |
| DARC-CWA | [DARC](#XL_DARC) CW Trainee Contest |
| DARC-FT4 | [DARC](#XL_DARC) FT4 Contest |
| DARC-HELL | [DARC](#XL_DARC) Hell Contest |
| DARC-MICROWAVE | [DARC](#XL_DARC) Microwave Contest |
| DARC-TRAINEE | [DARC](#XL_DARC) Trainee Contest |
| DARC-UKW-SPRING | [DARC](#XL_DARC) UKW Spring Contest |
| DARC-UKW-FIELD-DAY | [DARC](#XL_DARC) UKW Summer Contest |
| DARC-VHF-UHF-MICROWAVE | [DARC](#XL_DARC) VHF-, UHF-, Microwave Contest (May) |
| DARC-WAEDC-CW | WAE DX Contest (CW) |
| DARC-WAEDC-RTTY | WAE DX Contest (RTTY) |
| DARC-WAEDC-SSB | WAE DX Contest (SSB) |
| DARC-WAG | DARC Worked All Germany |
| DE-QSO-PARTY | Delaware QSO Party |
| DL-DX-RTTY | DL-DX RTTY Contest |
| DMC-RTTY | [DMC](#XL_DMC) RTTY Contest |
| EA-CNCW | [Concurso Nacional de Telegrafía](#XL_URE) |
| EA-DME | [Municipios Españoles](#XL_URE) |
| EA-MAJESTAD-CW | [His Majesty The King of Spain CW Contest](#XL_URE) (2022 and later) |
| EA-MAJESTAD-SSB | [His Majesty The King of Spain SSB Contest](#XL_URE) (2022 and later) |
| EA-PSK63 | [EA PSK63](#XL_URE) |
| EA-RTTY ([import-only](#Deprecation)) | [Unión de Radioaficionados Españoles RTTY Contest](#XL_URE) |
| EA-SMRE-CW | Su Majestad El Rey de España - CW (2021 and earlier) |
| EA-SMRE-SSB | Su Majestad El Rey de España - SSB (2021 and earlier) |
| EA-VHF-ATLANTIC | [Atlántico V-UHF](#XL_URE) |
| EA-VHF-COM | [Combinado de V-UHF](#XL_URE) |
| EA-VHF-COSTA-SOL | [Costa del Sol V-UHF](#XL_URE) |
| EA-VHF-EA | [Nacional VHF](#XL_URE) |
| EA-VHF-EA1RCS | [Segovia EA1RCS V-UHF](#XL_URE) |
| EA-VHF-QSL | [QSL V-UHF \& 50MHz](#XL_URE) |
| EA-VHF-SADURNI | [Sant Sadurni V-UHF](#XL_URE) |
| EA-WW-RTTY | [Unión de Radioaficionados Españoles RTTY Contest](#XL_URE) |
| EASTER | [DARC](#XL_DARC) Easter Contest |
| EPC-PSK63 | PSK63 QSO Party |
| EU Sprint | EU Sprint |
| EU-HF | EU HF Championship |
| EU-PSK-DX | EU PSK DX Contest |
| EUCW160M | European CW Association 160m CW Party |
| FALL SPRINT | FISTS Fall Sprint |
| FL-QSO-PARTY | Florida QSO Party |
| GA-QSO-PARTY | Georgia QSO Party |
| HA-DX | [Hungarian DX Contest](#XL_HA_DX_CONTEST) |
| HELVETIA | Helvetia Contest |
| HI-QSO-PARTY | Hawaiian QSO Party |
| HOLYLAND | [IARC](#XL_IARC) Holyland Contest |
| IA-QSO-PARTY | Iowa QSO Party |
| IARU-FIELD-DAY | DARC IARU Region 1 Field Day |
| IARU-HF | IARU HF World Championship |
| ICWC-MST | [ICWC](#XL_ICWC) Medium Speed Test |
| ID-QSO-PARTY | Idaho QSO Party |
| IL QSO Party | Illinois QSO Party |
| IN-QSO-PARTY | Indiana QSO Party |
| JARTS-WW-RTTY | JARTS WW RTTY |
| JIDX-CW | Japan International DX Contest (CW) |
| JIDX-SSB | Japan International DX Contest (SSB) |
| JT-DX-RTTY | Mongolian RTTY DX Contest |
| K1USN-SSO | [K1USN Slow Speed Open](#XL_K1USN_SSO) |
| K1USN-SST | [K1USN Slow Speed Test](#XL_K1USN_SST) |
| KS-QSO-PARTY | Kansas QSO Party |
| KY-QSO-PARTY | Kentucky QSO Party |
| LA-QSO-PARTY | Louisiana QSO Party |
| LDC-RTTY | [DRCG Long Distance Contest (RTTY)](#XL_DRCG_DL_DX_RTTY_CONTEST_GROUP) |
| LZ DX | LZ DX Contest |
| MAR-QSO-PARTY | Maritimes QSO Party |
| MD-QSO-PARTY | Maryland QSO Party |
| ME-QSO-PARTY | Maine QSO Party |
| MI-QSO-PARTY | Michigan QSO Party |
| MIDATLANTIC-QSO-PARTY | Mid-Atlantic QSO Party |
| MN-QSO-PARTY | Minnesota QSO Party |
| MO-QSO-PARTY | Missouri QSO Party |
| MS-QSO-PARTY | Mississippi QSO Party |
| MT-QSO-PARTY | Montana QSO Party |
| NA-SPRINT-CW | North America Sprint (CW) |
| NA-SPRINT-RTTY | North America Sprint (RTTY) |
| NA-SPRINT-SSB | North America Sprint (Phone) |
| NAQP-CW | North America QSO Party (CW) |
| NAQP-RTTY | North America QSO Party (RTTY) |
| NAQP-SSB | North America QSO Party (Phone) |
| NAVAL | [International Naval Contest](#XL_INC) (INC) |
| NC-QSO-PARTY | North Carolina QSO Party |
| ND-QSO-PARTY | North Dakota QSO Party |
| NE-QSO-PARTY | Nebraska QSO Party |
| NEQP | New England QSO Party |
| NH-QSO-PARTY | New Hampshire QSO Party |
| NJ-QSO-PARTY | New Jersey QSO Party |
| NM-QSO-PARTY | New Mexico QSO Party |
| NRAU-BALTIC-CW | NRAU-Baltic Contest (CW) |
| NRAU-BALTIC-SSB | NRAU-Baltic Contest (SSB) |
| NV-QSO-PARTY | Nevada QSO Party |
| NY-QSO-PARTY | New York QSO Party |
| OCEANIA-DX-CW | Oceania DX Contest (CW) |
| OCEANIA-DX-SSB | Oceania DX Contest (SSB) |
| OH-QSO-PARTY | Ohio QSO Party |
| OK-DX-RTTY | Czech Radio Club OK DX Contest |
| OK-OM-DX | Czech Radio Club OK-OM DX Contest |
| OK-QSO-PARTY | Oklahoma QSO Party |
| OMISS-QSO-PARTY | Old Man International Sideband Society QSO Party |
| ON-QSO-PARTY | Ontario QSO Party |
| OR-QSO-PARTY | Oregon QSO Party |
| ORARI-DX | [ORARI DX Contest](#XL_ORARI_DX_Contest) |
| PA-QSO-PARTY | Pennsylvania QSO Party |
| PACC | Dutch PACC Contest |
| PCC | [PCC](#XL_PCC)Pro CW Contest |
| PSK-DEATHMATCH | [MDXA](#XL_MDXA) PSK DeathMatch (2005-2010) |
| QC-QSO-PARTY | Quebec QSO Party |
| RAC ([import-only](#Deprecation)) | Canadian Amateur Radio Society Contest |
| RAC-CANADA-DAY | RAC Canada Day Contest |
| RAC-CANADA-WINTER | RAC Canada Winter Contest |
| RDAC | Russian District Award Contest |
| RDXC | Russian DX Contest |
| REF-160M | Reseau des Emetteurs Francais 160m Contest |
| REF-CW | Reseau des Emetteurs Francais Contest (CW) |
| REF-SSB | Reseau des Emetteurs Francais Contest (SSB) |
| REP-PORTUGAL-DAY-HF | Rede dos Emissores Portugueses [Portugal Day HF Contest](#XL_PORTUGAL_DAY_CONTEST) |
| RI-QSO-PARTY | Rhode Island QSO Party |
| RSGB-160 | 1.8MHz Contest |
| RSGB-21/28-CW | 21/28 MHz Contest (CW) |
| RSGB-21/28-SSB | 21/28 MHz Contest (SSB) |
| RSGB-80M-CC | 80m Club Championships |
| RSGB-AFS-CW | Affiliated Societies Team Contest (CW) |
| RSGB-AFS-SSB | Affiliated Societies Team Contest (SSB) |
| RSGB-CLUB-CALLS | Club Calls |
| RSGB-COMMONWEALTH | Commonwealth Contest |
| RSGB-IOTA | IOTA Contest |
| RSGB-LOW-POWER | Low Power Field Day |
| RSGB-NFD | National Field Day |
| RSGB-ROPOCO | RoPoCo |
| RSGB-SSB-FD | SSB Field Day |
| RUSSIAN-RTTY | Russian Radio RTTY Worldwide Contest |
| SAC-CW | Scandinavian Activity Contest (CW) |
| SAC-SSB | Scandinavian Activity Contest (SSB) |
| SARTG-RTTY | SARTG WW RTTY |
| SC-QSO-PARTY | South Carolina QSO Party |
| SCC-RTTY | SCC RTTY Championship |
| SD-QSO-PARTY | South Dakota QSO Party |
| ShortRY | [DARC](#XL_DARC) RTTY Short Contest |
| SKCC-SKS | [SKCC](#XL_SKCC) Straight Key Sprint |
| SKCC-SKSA | [SKCC](#XL_SKCC) Straight Key Sprint Asia |
| SKCC-SKSE | [SKCC](#XL_SKCC) Straight Key Sprint Europe |
| SKCC-WES | [SKCC](#XL_SKCC) Weekend Sprintathon |
| SMP-AUG | SSA Portabeltest |
| SMP-MAY | SSA Portabeltest |
| SP-DX-RTTY | PRC SPDX Contest (RTTY) |
| SPAR-WINTER-FD | SPAR Winter Field Day(2016 and earlier) |
| SPDXContest | SP DX Contest |
| SPRING SPRINT | FISTS Spring Sprint |
| SR-MARATHON | Scottish-Russian Marathon |
| STEW-PERRY | Stew Perry Topband Distance Challenge |
| SUMMER SPRINT | FISTS Summer Sprint |
| TARA-GRID-DIP | [TARA](#XL_TARA) Grid Dip PSK-RTTY Shindig |
| TARA-RTTY | [TARA](#XL_TARA) RTTY Mêlée |
| TARA-RUMBLE | [TARA](#XL_TARA) Rumble PSK Contest |
| TARA-SKIRMISH | [TARA](#XL_TARA) Skirmish Digital Prefix Contest |
| TEN-RTTY | [Ten-Meter RTTY Contest (before 2011)](#XL_RTTYCONTESTING_COM) |
| TMC-RTTY | The Makrothen Contest |
| TN-QSO-PARTY | Tennessee QSO Party |
| TX-QSO-PARTY | Texas QSO Party |
| UBA-DX-CW | UBA Contest (CW) |
| UBA-DX-SSB | UBA Contest (SSB) |
| UK-DX-BPSK63 | European PSK Club BPSK63 Contest |
| UK-DX-RTTY | UK DX RTTY Contest |
| UKR-CHAMP-RTTY | Open Ukraine RTTY Championship |
| UKRAINIAN DX | Ukrainian DX |
| UKSMG-6M-MARATHON | [UKSMG 6m Marathon](https://uksmg.org/summer-marathon.php) |
| UKSMG-SUMMER-ES | [UKSMG Summer Es Contest](https://uksmg.org/contest/) |
| URE-DX  ([import-only](#Deprecation)) | Ukrainian DX Contest |
| US-COUNTIES-QSO | Mobile Amateur Awards Club |
| UT-QSO-PARTY | Utah QSO Party |
| VA-QSO-PARTY | Virginia QSO Party |
| VENEZ-IND-DAY | RCV Venezuelan Independence Day Contest |
| VIRGINIA QSO PARTY ([import-only](#Deprecation)) | Virginia QSO Party |
| VOLTA-RTTY | Alessandro Volta RTTY DX Contest |
| VT-QSO-PARTY | [Vermont QSO Party](#XL_Vermont_QSO_Party) |
| WA-QSO-PARTY | Washington QSO Party |
| WFD | [Winter Field Day](#XL_Winter_Field_Day) (2017 and later) |
| WI-QSO-PARTY | Wisconsin QSO Party |
| WIA-HARRY ANGEL | [WIA](#XL_WIA) Harry Angel Memorial 80m Sprint |
| WIA-JMMFD | [WIA](#XL_WIA) John Moyle Memorial Field Day |
| WIA-OCDX | [WIA](#XL_WIA) Oceania DX (OCDX) Contest |
| WIA-REMEMBRANCE | [WIA](#XL_WIA) Remembrance Day |
| WIA-ROSS HULL | [WIA](#XL_WIA) Ross Hull Memorial VHF/UHF Contest |
| WIA-TRANS TASMAN | [WIA](#XL_WIA) Trans Tasman Low Bands Challenge |
| WIA-VHF/UHF FD | [WIA](#XL_WIA) VHF UHF Field Days |
| WIA-VK SHIRES | [WIA](#XL_WIA) VK Shires |
| WINTER SPRINT | FISTS Winter Sprint |
| WV-QSO-PARTY | West Virginia QSO Party |
| WW-DIGI | [World Wide Digi DX Contest](#XL_WW_DIGI) |
| WY-QSO-PARTY | Wyoming QSO Party |
| XE-INTL-RTTY | Mexico International Contest (RTTY) |
| YOHFDX | [YODX HF contest](#XL_YODX) |
| YUDXC | YU DX Contest |

#### **III.B.6.** <a id="Continent_Enumeration"></a>**Continent Enumeration**

| **Abbreviation** | **Continent** |
| :--- | :--- |
| NA | North America |
| SA | South America |
| EU | Europe |
| AF | Africa |
| OC | Oceania |
| AS | Asia |
| AN | Antarctica |

#### **III.B.7.** <a id="Credit_Enumeration"></a>**Credit Enumeration**

| Credit For | Sponsor | Award | Facet |
| :--- | :--- | :--- | :--- |
| CQDX | CQ Magazine | DX | Mixed |
| CQDX\_BAND | CQ Magazine | DX | Band |
| CQDX\_MODE | CQ Magazine | DX | Mode |
| CQDX\_MOBILE | CQ Magazine | DX | Mobile |
| CQDX\_QRP | CQ Magazine | DX | QRP |
| CQDX\_SATELLITE | CQ Magazine | DX | Satellite |
| CQDXFIELD | CQ Magazine | DX Field | Mixed |
| CQDXFIELD\_BAND | CQ Magazine | DX Field | Band |
| CQDXFIELD\_MODE | CQ Magazine | DX Field | Mode |
| CQDXFIELD\_MOBILE | CQ Magazine | DX Field | Mobile |
| CQDXFIELD\_QRP | CQ Magazine | DX Field | QRP |
| CQDXFIELD\_SATELLITE | CQ Magazine | DX Field | Satellite |
| CQWAZ\_MIXED | CQ Magazine | Worked All Zones (WAZ) | Mixed |
| CQWAZ\_BAND | CQ Magazine | Worked All Zones (WAZ) | Band |
| CQWAZ\_MODE | CQ Magazine | Worked All Zones (WAZ) | Mode |
| CQWAZ\_SATELLITE | CQ Magazine | Worked All Zones (WAZ) | Satellite |
| CQWAZ\_EME | CQ Magazine | Worked All Zones (WAZ) | EME |
| CQWAZ\_MOBILE | CQ Magazine | Worked All Zones (WAZ) | Mobile |
| CQWAZ\_QRP | CQ Magazine | Worked All Zones (WAZ) | QRP |
| CQWPX | CQ Magazine | WPX | Mixed |
| CQWPX\_BAND | CQ Magazine | WPX | Band |
| CQWPX\_MODE | CQ Magazine | WPX | Mode |
| DXCC | ARRL | DX Century Club (DXCC) | Mixed |
| DXCC\_BAND | ARRL | DX Century Club (DXCC) | Band |
| DXCC\_MODE | ARRL | DX Century Club (DXCC) | Mode |
| DXCC\_SATELLITE | ARRL | DX Century Club (DXCC) | Satellite |
| EAUSTRALIA | eQSL | eAustralia | Mixed |
| ECANADA | eQSL | eCanada | Mixed |
| ECOUNTY\_STATE | eQSL | eCounty | State |
| EDX | eQSL | eDX | Mixed |
| EDX100 | eQSL | eDX100 | Mixed |
| EDX100\_BAND | eQSL | eDX100 | Band |
| EDX100\_MODE | eQSL | eDX100 | Mode |
| EECHOLINK50 | eQSL | eEcholink50 | Echolink |
| EGRID\_BAND | eQSL | eGrid | Band |
| EGRID\_SATELLITE | eQSL | eGrid | Satellite |
| EPFX300 | eQSL | ePfx300 | Mixed |
| EPFX300\_MODE | eQSL | ePfx300 | Mode |
| EWAS | eQSL | eWAS | Mixed |
| EWAS\_BAND | eQSL | eWAS | Band |
| EWAS\_MODE | eQSL | eWAS | Mode |
| EWAS\_SATELLITE | eQSL | eWAS | Satellite |
| EZ40 | eQSL | eZ40 | Mixed |
| EZ40\_MODE | eQSL | eZ40 | Mode |
| FFMA | ARRL | Fred Fish Memorial Award (FFMA) | Mixed |
| IOTA | RSGB | Islands on the Air (IOTA) | Mixed |
| IOTA\_BASIC | RSGB | Islands on the Air (IOTA) | Mixed |
| IOTA\_CONT | RSGB | Islands on the Air (IOTA) | Continent |
| IOTA\_GROUP | RSGB | Islands on the Air (IOTA) | Group |
| RDA | TAG | Russian Districts Award (RDA) | Mixed |
| USACA | CQ Magazine | United States of America Counties (USA-CA) | Mixed |
| VUCC\_BAND | ARRL | VHF/UHF Century Club Program (VUCC) | Band |
| VUCC\_SATELLITE | ARRL | VHF/UHF Century Club Program (VUCC) | Satellite |
| WAB | WAB AG | Worked All Britain (WAB) | Mixed |
| WAC | IARU | Worked All Continents (WAC) | Mixed |
| WAC\_BAND | IARU | Worked All Continents (WAC) | Band |
| WAE | DARC | Worked All Europe (WAE) | Mixed |
| WAE\_BAND | DARC | Worked All Europe (WAE) | Band |
| WAE\_MODE | DARC | Worked All Europe (WAE) | Mode |
| WAIP | ARI | Worked All Italian Provinces (WAIP) | Mixed |
| WAIP\_BAND | ARI | Worked All Italian Provinces (WAIP) | Band |
| WAIP\_MODE | ARI | Worked All Italian Provinces (WAIP) | Mode |
| WAS | ARRL | Worked All States (WAS) | Mixed |
| WAS\_BAND | ARRL | Worked All States (WAS) | Band |
| WAS\_EME | ARRL | Worked All States (WAS) | EME |
| WAS\_MODE | ARRL | Worked All States (WAS) | Mode |
| WAS\_NOVICE | ARRL | Worked All States (WAS) | Novice |
| WAS\_QRP | ARRL | Worked All States (WAS) | QRP |
| WAS\_SATELLITE | ARRL | Worked All States (WAS) | Satellite |
| WITUZ | RSGB | Worked ITU Zones (WITUZ) | Mixed |
| WITUZ\_BAND | RSGB | Worked ITU Zones (WITUZ) | Band |

#### **III.B.8.** <a id="DXCC_Entity_Code_Enumeration"></a>**DXCC Entity Code Enumeration**

| **Entity Code** | **Entity Name** | **Deleted** |
| :--- | :--- | :--- |
| 0 | None (the [contacted station](#QSO_Field_CALL) is known to not be within a DXCC entity) |  |
| 1 | CANADA |  |
| 2 | ABU AIL IS. | Y |
| 3 | AFGHANISTAN |  |
| 4 | AGALEGA \& ST. BRANDON IS. |  |
| 5 | ALAND IS. |  |
| 6 | ALASKA |  |
| 7 | ALBANIA |  |
| 8 | ALDABRA | Y |
| 9 | AMERICAN SAMOA |  |
| 10 | AMSTERDAM \& ST. PAUL IS. |  |
| 11 | ANDAMAN \& NICOBAR IS. |  |
| 12 | ANGUILLA |  |
| 13 | ANTARCTICA |  |
| 14 | ARMENIA |  |
| 15 | ASIATIC RUSSIA |  |
| 16 | NEW ZEALAND SUBANTARCTIC ISLANDS |  |
| 17 | AVES I. |  |
| 18 | AZERBAIJAN |  |
| 19 | BAJO NUEVO | Y |
| 20 | BAKER \& HOWLAND IS. |  |
| 21 | BALEARIC IS. |  |
| 22 | PALAU |  |
| 23 | BLENHEIM REEF | Y |
| 24 | BOUVET |  |
| 25 | BRITISH NORTH BORNEO | Y |
| 26 | BRITISH SOMALILAND | Y |
| 27 | BELARUS |  |
| 28 | CANAL ZONE | Y |
| 29 | CANARY IS. |  |
| 30 | CELEBE \& MOLUCCA IS. | Y |
| 31 | C. KIRIBATI (BRITISH PHOENIX IS.) |  |
| 32 | CEUTA \& MELILLA |  |
| 33 | CHAGOS IS. |  |
| 34 | CHATHAM IS. |  |
| 35 | CHRISTMAS I. |  |
| 36 | CLIPPERTON I. |  |
| 37 | COCOS I. |  |
| 38 | COCOS (KEELING) IS. |  |
| 39 | COMOROS | Y |
| 40 | CRETE |  |
| 41 | CROZET I. |  |
| 42 | DAMAO, DIU | Y |
| 43 | DESECHEO I. |  |
| 44 | DESROCHES | Y |
| 45 | DODECANESE |  |
| 46 | EAST MALAYSIA |  |
| 47 | EASTER I. |  |
| 48 | E. KIRIBATI (LINE IS.) |  |
| 49 | EQUATORIAL GUINEA |  |
| 50 | MEXICO |  |
| 51 | ERITREA |  |
| 52 | ESTONIA |  |
| 53 | ETHIOPIA |  |
| 54 | EUROPEAN RUSSIA |  |
| 55 | FARQUHAR | Y |
| 56 | FERNANDO DE NORONHA |  |
| 57 | FRENCH EQUATORIAL AFRICA | Y |
| 58 | FRENCH INDO-CHINA | Y |
| 59 | FRENCH WEST AFRICA | Y |
| 60 | BAHAMAS |  |
| 61 | FRANZ JOSEF LAND |  |
| 62 | BARBADOS |  |
| 63 | FRENCH GUIANA |  |
| 64 | BERMUDA |  |
| 65 | BRITISH VIRGIN IS. |  |
| 66 | BELIZE |  |
| 67 | FRENCH INDIA | Y |
| 68 | KUWAIT/SAUDI ARABIA NEUTRAL ZONE | Y |
| 69 | CAYMAN IS. |  |
| 70 | CUBA |  |
| 71 | GALAPAGOS IS. |  |
| 72 | DOMINICAN REPUBLIC |  |
| 74 | EL SALVADOR |  |
| 75 | GEORGIA |  |
| 76 | GUATEMALA |  |
| 77 | GRENADA |  |
| 78 | HAITI |  |
| 79 | GUADELOUPE |  |
| 80 | HONDURAS |  |
| 81 | GERMANY | Y |
| 82 | JAMAICA |  |
| 84 | MARTINIQUE |  |
| 85 | BONAIRE, CURACAO | Y |
| 86 | NICARAGUA |  |
| 88 | PANAMA |  |
| 89 | TURKS \& CAICOS IS. |  |
| 90 | TRINIDAD \& TOBAGO |  |
| 91 | ARUBA |  |
| 93 | GEYSER REEF | Y |
| 94 | ANTIGUA \& BARBUDA |  |
| 95 | DOMINICA |  |
| 96 | MONTSERRAT |  |
| 97 | ST. LUCIA |  |
| 98 | ST. VINCENT |  |
| 99 | GLORIOSO IS. |  |
| 100 | ARGENTINA |  |
| 101 | GOA | Y |
| 102 | GOLD COAST, TOGOLAND | Y |
| 103 | GUAM |  |
| 104 | BOLIVIA |  |
| 105 | GUANTANAMO BAY |  |
| 106 | GUERNSEY |  |
| 107 | GUINEA |  |
| 108 | BRAZIL |  |
| 109 | GUINEA-BISSAU |  |
| 110 | HAWAII |  |
| 111 | HEARD I. |  |
| 112 | CHILE |  |
| 113 | IFNI | Y |
| 114 | ISLE OF MAN |  |
| 115 | ITALIAN SOMALILAND | Y |
| 116 | COLOMBIA |  |
| 117 | ITU HQ |  |
| 118 | JAN MAYEN |  |
| 119 | JAVA | Y |
| 120 | ECUADOR |  |
| 122 | JERSEY |  |
| 123 | JOHNSTON I. |  |
| 124 | JUAN DE NOVA, EUROPA |  |
| 125 | JUAN FERNANDEZ IS. |  |
| 126 | KALININGRAD |  |
| 127 | KAMARAN IS. | Y |
| 128 | KARELO-FINNISH REPUBLIC | Y |
| 129 | GUYANA |  |
| 130 | KAZAKHSTAN |  |
| 131 | KERGUELEN IS. |  |
| 132 | PARAGUAY |  |
| 133 | KERMADEC IS. |  |
| 134 | KINGMAN REEF | Y |
| 135 | KYRGYZSTAN |  |
| 136 | PERU |  |
| 137 | REPUBLIC OF KOREA |  |
| 138 | KURE I. |  |
| 139 | KURIA MURIA I. | Y |
| 140 | SURINAME |  |
| 141 | FALKLAND IS. |  |
| 142 | LAKSHADWEEP IS. |  |
| 143 | LAOS |  |
| 144 | URUGUAY |  |
| 145 | LATVIA |  |
| 146 | LITHUANIA |  |
| 147 | LORD HOWE I. |  |
| 148 | VENEZUELA |  |
| 149 | AZORES |  |
| 150 | AUSTRALIA |  |
| 151 | MALYJ VYSOTSKIJ I. | Y |
| 152 | MACAO |  |
| 153 | MACQUARIE I. |  |
| 154 | YEMEN ARAB REPUBLIC | Y |
| 155 | MALAYA | Y |
| 157 | NAURU |  |
| 158 | VANUATU |  |
| 159 | MALDIVES |  |
| 160 | TONGA |  |
| 161 | MALPELO I. |  |
| 162 | NEW CALEDONIA |  |
| 163 | PAPUA NEW GUINEA |  |
| 164 | MANCHURIA | Y |
| 165 | MAURITIUS |  |
| 166 | MARIANA IS. |  |
| 167 | MARKET REEF |  |
| 168 | MARSHALL IS. |  |
| 169 | MAYOTTE |  |
| 170 | NEW ZEALAND |  |
| 171 | MELLISH REEF |  |
| 172 | PITCAIRN I. |  |
| 173 | MICRONESIA |  |
| 174 | MIDWAY I. |  |
| 175 | FRENCH POLYNESIA |  |
| 176 | FIJI |  |
| 177 | MINAMI TORISHIMA |  |
| 178 | MINERVA REEF | Y |
| 179 | MOLDOVA |  |
| 180 | MOUNT ATHOS |  |
| 181 | MOZAMBIQUE |  |
| 182 | NAVASSA I. |  |
| 183 | NETHERLANDS BORNEO | Y |
| 184 | NETHERLANDS NEW GUINEA | Y |
| 185 | SOLOMON IS. |  |
| 186 | NEWFOUNDLAND, LABRADOR | Y |
| 187 | NIGER |  |
| 188 | NIUE |  |
| 189 | NORFOLK I. |  |
| 190 | SAMOA |  |
| 191 | NORTH COOK IS. |  |
| 192 | OGASAWARA |  |
| 193 | OKINAWA (RYUKYU IS.) | Y |
| 194 | OKINO TORI-SHIMA | Y |
| 195 | ANNOBON I. |  |
| 196 | PALESTINE | Y |
| 197 | PALMYRA \& JARVIS IS. |  |
| 198 | PAPUA TERRITORY | Y |
| 199 | PETER 1 I. |  |
| 200 | PORTUGUESE TIMOR | Y |
| 201 | PRINCE EDWARD \& MARION IS. |  |
| 202 | PUERTO RICO |  |
| 203 | ANDORRA |  |
| 204 | REVILLAGIGEDO |  |
| 205 | ASCENSION I. |  |
| 206 | AUSTRIA |  |
| 207 | RODRIGUES I. |  |
| 208 | RUANDA-URUNDI | Y |
| 209 | BELGIUM |  |
| 210 | SAAR | Y |
| 211 | SABLE I. |  |
| 212 | BULGARIA |  |
| 213 | SAINT MARTIN |  |
| 214 | CORSICA |  |
| 215 | CYPRUS |  |
| 216 | SAN ANDRES \& PROVIDENCIA |  |
| 217 | SAN FELIX \& SAN AMBROSIO |  |
| 218 | CZECHOSLOVAKIA | Y |
| 219 | SAO TOME \& PRINCIPE |  |
| 220 | SARAWAK | Y |
| 221 | DENMARK |  |
| 222 | FAROE IS. |  |
| 223 | ENGLAND |  |
| 224 | FINLAND |  |
| 225 | SARDINIA |  |
| 226 | SAUDI ARABIA/IRAQ NEUTRAL ZONE | Y |
| 227 | FRANCE |  |
| 228 | SERRANA BANK \& RONCADOR CAY | Y |
| 229 | GERMAN DEMOCRATIC REPUBLIC | Y |
| 230 | FEDERAL REPUBLIC OF GERMANY |  |
| 231 | SIKKIM | Y |
| 232 | SOMALIA |  |
| 233 | GIBRALTAR |  |
| 234 | SOUTH COOK IS. |  |
| 235 | SOUTH GEORGIA I. |  |
| 236 | GREECE |  |
| 237 | GREENLAND |  |
| 238 | SOUTH ORKNEY IS. |  |
| 239 | HUNGARY |  |
| 240 | SOUTH SANDWICH IS. |  |
| 241 | SOUTH SHETLAND IS. |  |
| 242 | ICELAND |  |
| 243 | PEOPLE'S DEMOCRATIC REP. OF YEMEN | Y |
| 244 | SOUTHERN SUDAN | Y |
| 245 | IRELAND |  |
| 246 | SOVEREIGN MILITARY ORDER OF MALTA |  |
| 247 | SPRATLY IS. |  |
| 248 | ITALY |  |
| 249 | ST. KITTS \& NEVIS |  |
| 250 | ST. HELENA |  |
| 251 | LIECHTENSTEIN |  |
| 252 | ST. PAUL I. |  |
| 253 | ST. PETER \& ST. PAUL ROCKS |  |
| 254 | LUXEMBOURG |  |
| 255 | ST. MAARTEN, SABA, ST. EUSTATIUS | Y |
| 256 | MADEIRA IS. |  |
| 257 | MALTA |  |
| 258 | SUMATRA | Y |
| 259 | SVALBARD |  |
| 260 | MONACO |  |
| 261 | SWAN IS. | Y |
| 262 | TAJIKISTAN |  |
| 263 | NETHERLANDS |  |
| 264 | TANGIER | Y |
| 265 | NORTHERN IRELAND |  |
| 266 | NORWAY |  |
| 267 | TERRITORY OF NEW GUINEA | Y |
| 268 | TIBET | Y |
| 269 | POLAND |  |
| 270 | TOKELAU IS. |  |
| 271 | TRIESTE | Y |
| 272 | PORTUGAL |  |
| 273 | TRINDADE \& MARTIM VAZ IS. |  |
| 274 | TRISTAN DA CUNHA \& GOUGH I. |  |
| 275 | ROMANIA |  |
| 276 | TROMELIN I. |  |
| 277 | ST. PIERRE \& MIQUELON |  |
| 278 | SAN MARINO |  |
| 279 | SCOTLAND |  |
| 280 | TURKMENISTAN |  |
| 281 | SPAIN |  |
| 282 | TUVALU |  |
| 283 | UK SOVEREIGN BASE AREAS ON CYPRUS |  |
| 284 | SWEDEN |  |
| 285 | VIRGIN IS. |  |
| 286 | UGANDA |  |
| 287 | SWITZERLAND |  |
| 288 | UKRAINE |  |
| 289 | UNITED NATIONS HQ |  |
| 291 | UNITED STATES OF AMERICA |  |
| 292 | UZBEKISTAN |  |
| 293 | VIET NAM |  |
| 294 | WALES |  |
| 295 | VATICAN |  |
| 296 | SERBIA |  |
| 297 | WAKE I. |  |
| 298 | WALLIS \& FUTUNA IS. |  |
| 299 | WEST MALAYSIA |  |
| 301 | W. KIRIBATI (GILBERT IS. ) |  |
| 302 | WESTERN SAHARA |  |
| 303 | WILLIS I. |  |
| 304 | BAHRAIN |  |
| 305 | BANGLADESH |  |
| 306 | BHUTAN |  |
| 307 | ZANZIBAR | Y |
| 308 | COSTA RICA |  |
| 309 | MYANMAR |  |
| 312 | CAMBODIA |  |
| 315 | SRI LANKA |  |
| 318 | CHINA |  |
| 321 | HONG KONG |  |
| 324 | INDIA |  |
| 327 | INDONESIA |  |
| 330 | IRAN |  |
| 333 | IRAQ |  |
| 336 | ISRAEL |  |
| 339 | JAPAN |  |
| 342 | JORDAN |  |
| 344 | DEMOCRATIC PEOPLE'S REP. OF KOREA |  |
| 345 | BRUNEI DARUSSALAM |  |
| 348 | KUWAIT |  |
| 354 | LEBANON |  |
| 363 | MONGOLIA |  |
| 369 | NEPAL |  |
| 370 | OMAN |  |
| 372 | PAKISTAN |  |
| 375 | PHILIPPINES |  |
| 376 | QATAR |  |
| 378 | SAUDI ARABIA |  |
| 379 | SEYCHELLES |  |
| 381 | SINGAPORE |  |
| 382 | DJIBOUTI |  |
| 384 | SYRIA |  |
| 386 | TAIWAN |  |
| 387 | THAILAND |  |
| 390 | TURKEY |  |
| 391 | UNITED ARAB EMIRATES |  |
| 400 | ALGERIA |  |
| 401 | ANGOLA |  |
| 402 | BOTSWANA |  |
| 404 | BURUNDI |  |
| 406 | CAMEROON |  |
| 408 | CENTRAL AFRICA |  |
| 409 | CAPE VERDE |  |
| 410 | CHAD |  |
| 411 | COMOROS |  |
| 412 | REPUBLIC OF THE CONGO |  |
| 414 | DEMOCRATIC REPUBLIC OF THE CONGO |  |
| 416 | BENIN |  |
| 420 | GABON |  |
| 422 | THE GAMBIA |  |
| 424 | GHANA |  |
| 428 | COTE D'IVOIRE |  |
| 430 | KENYA |  |
| 432 | LESOTHO |  |
| 434 | LIBERIA |  |
| 436 | LIBYA |  |
| 438 | MADAGASCAR |  |
| 440 | MALAWI |  |
| 442 | MALI |  |
| 444 | MAURITANIA |  |
| 446 | MOROCCO |  |
| 450 | NIGERIA |  |
| 452 | ZIMBABWE |  |
| 453 | REUNION I. |  |
| 454 | RWANDA |  |
| 456 | SENEGAL |  |
| 458 | SIERRA LEONE |  |
| 460 | ROTUMA I. |  |
| 462 | REPUBLIC OF SOUTH AFRICA |  |
| 464 | NAMIBIA |  |
| 466 | SUDAN |  |
| 468 | KINGDOM OF ESWATINI |  |
| 470 | TANZANIA |  |
| 474 | TUNISIA |  |
| 478 | EGYPT |  |
| 480 | BURKINA FASO |  |
| 482 | ZAMBIA |  |
| 483 | TOGO |  |
| 488 | WALVIS BAY | Y |
| 489 | CONWAY REEF |  |
| 490 | BANABA I. (OCEAN I.) |  |
| 492 | YEMEN |  |
| 493 | PENGUIN IS. | Y |
| 497 | CROATIA |  |
| 499 | SLOVENIA |  |
| 501 | BOSNIA-HERZEGOVINA |  |
| 502 | NORTH MACEDONIA (REPUBLIC OF) |  |
| 503 | CZECH REPUBLIC |  |
| 504 | SLOVAK REPUBLIC |  |
| 505 | PRATAS I. |  |
| 506 | SCARBOROUGH REEF |  |
| 507 | TEMOTU PROVINCE |  |
| 508 | AUSTRAL I. |  |
| 509 | MARQUESAS IS. |  |
| 510 | PALESTINE |  |
| 511 | TIMOR-LESTE |  |
| 512 | CHESTERFIELD IS. |  |
| 513 | DUCIE I. |  |
| 514 | MONTENEGRO |  |
| 515 | SWAINS I. |  |
| 516 | SAINT BARTHELEMY |  |
| 517 | CURACAO |  |
| 518 | SINT MAARTEN |  |
| 519 | SABA \& ST. EUSTATIUS |  |
| 520 | BONAIRE |  |
| 521 | SOUTH SUDAN (REPUBLIC OF) |  |
| 522 | REPUBLIC OF KOSOVO |  |

#### **III.B.9.** <a id="EQSL_AG_Enumeration"></a>**EQSL\_AG Enumeration**

| **Status** | **Description** |
| :--- | :--- |
| Y | The QSO's callsign holds [eQSL.cc's](#XL_EQSL) ["Authenticity Guaranteed"](#XL_EQSL_CTOC_QSO_VERIFICATION) status |
| N | The QSO's callsign does not hold [eQSL.cc's](#XL_EQSL) ["Authenticity Guaranteed"](#XL_EQSL_CTOC_QSO_VERIFICATION) status |
| U | Unspecified (Default) |

#### **III.B.10.** <a id="Mode_Enumeration"></a>**Mode Enumeration**

| **Mode** | **Submodes** | **Description** |
| :--- | :--- | :--- |
| AM |  |  |
| ARDOP |  | Amateur Radio Digital Open Protocol |
| ATV |  |  |
| CHIP | CHIP64, CHIP128 |  |
| CLO |  |  |
| CONTESTI |  |  |
| CW | PCW |  |
| DIGITALVOICE | C4FM, DMR, DSTAR, FREEDV, M17 |  |
| DOMINO | DOM-M, DOM4, DOM5, DOM8, DOM11, DOM16, DOM22, DOM44, DOM88, DOMINOEX, DOMINOF |  |
| DYNAMIC | FREEDATA, VARA HF, VARA SATELLITE, VARA FM 1200, VARA FM 9600 |  |
| FAX |  |  |
| FM |  |  |
| FSK441 |  |  |
| FSK | SCAMP\_FAST, SCAMP\_SLOW, SCAMP\_VSLOW | Frequency shift keying |
| FT8 |  | [Franke-Taylor design, 8-FSK modulation](#XL_FT4_FT8_Protocols) |
| HELL | FMHELL, FSKH105, FSKH245, FSKHELL, HELL80, HELLX5, HELLX9, HFSK, PSKHELL, SLOWHELL |  |
| ISCAT | ISCAT-A, ISCAT-B |  |
| JT4 | JT4A, JT4B, JT4C, JT4D, JT4E, JT4F, JT4G |  |
| JT6M |  |  |
| JT9 | JT9-1, JT9-2, JT9-5, JT9-10, JT9-30, JT9A, JT9B, JT9C, JT9D, JT9E, JT9E FAST, JT9F, JT9F FAST, JT9G, JT9G FAST, JT9H, JT9H FAST |  |
| JT44 |  |  |
| JT65 | JT65A, JT65B, JT65B2, JT65C, JT65C2 |  |
| MFSK | FSQCALL, FST4, FST4W, FT2, FT4, JS8, JTMS, JTTY, MFSK4, MFSK8, MFSK11, MFSK16, MFSK22, MFSK31, MFSK32, MFSK64, MFSK64L, MFSK128 MFSK128L, Q65 |  |
| MSK144 |  |  |
| MTONE | SCAMP\_OO, SCAMP\_OO\_SLW | Single modulated tone |
| MT63 |  |  |
| OFDM | RIBBIT\_PIX, RIBBIT\_SMS | [Orthogonal Frequency-Division Multiplexing](#XL_OFDM) including COFDM |
| OLIVIA | OLIVIA 4/125, OLIVIA 4/250, OLIVIA 8/250, OLIVIA 8/500, OLIVIA 16/500, OLIVIA 16/1000, OLIVIA 32/1000 |  |
| OPERA | OPERA-BEACON, OPERA-QSO |  |
| PAC | PAC2, PAC3, PAC4 |  |
| PAX | PAX2 |  |
| PKT |  |  |
| PSK | 8PSK125, 8PSK125F, 8PSK125FL, 8PSK250, 8PSK250F, 8PSK250FL, 8PSK500, 8PSK500F, 8PSK1000, 8PSK1000F, 8PSK1200F, FSK31, PSK10, PSK31, PSK63, PSK63F, PSK63RC4, PSK63RC5, PSK63RC10, PSK63RC20, PSK63RC32, PSK125, PSK125C12, PSK125R, PSK125RC10, PSK125RC12, PSK125RC16, PSK125RC4, PSK125RC5, PSK250, PSK250C6, PSK250R, PSK250RC2, PSK250RC3, PSK250RC5, PSK250RC6, PSK250RC7, PSK500, PSK500C2, PSK500C4, PSK500R, PSK500RC2, PSK500RC3, PSK500RC4, PSK800C2, PSK800RC2, PSK1000, PSK1000C2, PSK1000R, PSK1000RC2, PSKAM10, PSKAM31, PSKAM50, PSKFEC31, QPSK31, QPSK63, QPSK125, QPSK250, QPSK500, SIM31 |  |
| PSK2K |  |  |
| Q15 |  |  |
| QRA64 | QRA64A, QRA64B, QRA64C, QRA64D, QRA64E |  |
| ROS | ROS-EME, ROS-HF, ROS-MF |  |
| RTTY | ASCI |  |
| RTTYM |  |  |
| SSB | LSB, USB |  |
| SSTV |  |  |
| T10 |  | [Tonal 10 digital mode](#XL_JTDX_Website) with focus on sensitivity, band capacity and resistance to the HF Doppler frequency spread |
| THOR | THOR-M, THOR4, THOR5, THOR8, THOR11, THOR16, THOR22, THOR25X4, THOR50X1, THOR50X2, THOR100 |  |
| THRB | THRBX, THRBX1, THRBX2, THRBX4, THROB1, THROB2, THROB4 |  |
| TOR | AMTORFEC, GTOR, NAVTEX, SITORB |  |
| V4 |  |  |
| VOI |  |  |
| WINMOR |  |  |
| WSPR |  |  |
| AMTORFEC  ([import-only](#Deprecation))  |  |  |
| ASCI  ([import-only](#Deprecation))  |  |  |
| C4FM  ([import-only](#Deprecation))  |  | C4FM 4-level FSK Technology<br> <br>*Imported QSOs with \<MODE:4\>C4FM\> must be exported as:*<br>*`<MODE:12>DIGITALVOICE <SUBMODE:4>C4FM`* |
| CHIP64  ([import-only](#Deprecation))  |  |  |
| CHIP128  ([import-only](#Deprecation))  |  |  |
| DOMINOF  ([import-only](#Deprecation))  |  |  |
| DSTAR  ([import-only](#Deprecation))  |  | Digital Smart Technologies for Amateur Radio<br> <br>*Imported QSOs with \<MODE:5\>DSTAR must be exported as:*<br>*`<MODE:12>DIGITALVOICE <SUBMODE:5>DSTAR`* |
| FMHELL  ([import-only](#Deprecation))  |  |  |
| FSK31  ([import-only](#Deprecation))  |  |  |
| GTOR  ([import-only](#Deprecation))  |  |  |
| HELL80  ([import-only](#Deprecation))  |  |  |
| HFSK  ([import-only](#Deprecation))  |  |  |
| JT4A  ([import-only](#Deprecation))  |  |  |
| JT4B  ([import-only](#Deprecation))  |  |  |
| JT4C  ([import-only](#Deprecation))  |  |  |
| JT4D  ([import-only](#Deprecation))  |  |  |
| JT4E  ([import-only](#Deprecation))  |  |  |
| JT4F  ([import-only](#Deprecation))  |  |  |
| JT4G  ([import-only](#Deprecation))  |  |  |
| JT65A  ([import-only](#Deprecation))  |  |  |
| JT65B  ([import-only](#Deprecation))  |  |  |
| JT65C  ([import-only](#Deprecation))  |  |  |
| MFSK8  ([import-only](#Deprecation))  |  |  |
| MFSK16  ([import-only](#Deprecation))  |  |  |
| PAC2  ([import-only](#Deprecation))  |  |  |
| PAC3  ([import-only](#Deprecation))  |  |  |
| PAX2  ([import-only](#Deprecation))  |  |  |
| PCW  ([import-only](#Deprecation))  |  |  |
| PSK10  ([import-only](#Deprecation))  |  |  |
| PSK31  ([import-only](#Deprecation))  |  |  |
| PSK63  ([import-only](#Deprecation))  |  |  |
| PSK63F  ([import-only](#Deprecation))  |  |  |
| PSK125  ([import-only](#Deprecation))  |  |  |
| PSKAM10  ([import-only](#Deprecation))  |  |  |
| PSKAM31  ([import-only](#Deprecation))  |  |  |
| PSKAM50  ([import-only](#Deprecation))  |  |  |
| PSKFEC31  ([import-only](#Deprecation))  |  |  |
| PSKHELL  ([import-only](#Deprecation))  |  |  |
| QPSK31  ([import-only](#Deprecation))  |  |  |
| QPSK63  ([import-only](#Deprecation))  |  |  |
| QPSK125  ([import-only](#Deprecation))  |  |  |
| THRBX  ([import-only](#Deprecation))  |  |  |

#### **III.B.11.** <a id="Morse_Key_Type_Enumeration"></a>**Morse Key Type Enumeration**

| **Abbreviation** | **Meaning** | **Characteristics** | **Morse Composition** | **Examples** |
| :---: | :---: | :---: | :---: | :---: |
| SK | Straight Key | a single control which actuates a single switch. | a human makes the dits and dahs and builds characters | Lionel J-38 |
| SS | Sideswiper | a single control which actuates a SPDT (single poll, double throw) switch. | a human makes the dits and dahs and builds characters | W1SFR Green Machine Torsion Bar Cootie |
| BUG | Mechanical semi-automatic keyer or Bug | a control which actuates a switch as well as a control which actuates a spring and pendulum mechanism which actuates a switch. Both switches are wired in parallel. | a machine makes the dits and a human makes the dahs and builds characters. | Vibroplex Blue Racer Deluxe |
| FAB | Mechanical fully-automatic keyer or Bug | a control which actuates one of two separate spring and pendulum mechanisms at a time, each of which actuates a switch. Both switches are wired in parallel. | a machine makes the dits and the dahs and a human builds characters. | GHD GN209FA fully-automatic bug |
| SP | Single Paddle | a single control which actuates two independent switches. | a machine makes the dits and the dahs and a human builds the characters. | American Morse Mini-B |
| DP | Dual Paddle | two controls which actuate independent switches. | a machine makes the dits and the dahs and a human builds the characters. | Begali Sculpture, VK3IL pressure paddles, M0UKD capacitive touch paddles |
| CPU | Computer Driven | an electronic device performs the actuation of the switch. | a machine makes the dits and dahs to build the characters. | N1MM+ Logging Software |

#### **III.B.12.** <a id="Primary_Administrative_Subdivision"></a>**Primary Administrative Subdivision Enumeration**

| <a id="Enumeration_for_Country_Code_1_Canada"></a>**Enumeration for Country Code 1 (Canada)** |  |  |  |
| :--- | --- | --- | --- |
| **Code** | **Primary Administrative Subdivision** | **CQ Zone** | **ITU Zone** |
| NS | Nova Scotia | 05 | 09 |
| QC | Québec | 02,05 | 04,09 |
| ON | Ontario | 04 | 03,04 |
| MB | Manitoba | 04 | 03,04 |
| SK | Saskatchewan | 04 | 03 |
| AB | Alberta | 04 | 02 |
| BC | British Columbia | 03 | 02 |
| NT | Northwest Territories | 01,02,04 | 03,04,75 |
| NB | New Brunswick | 05 | 09 |
| NL | Newfoundland and Labrador | 02,05 | 09 |
| YT | Yukon | 01 | 02 |
| PE | Prince Edward Island | 05 | 09 |
| NU | Nunavut | 02 | 04,09 |

| **Enumeration for Country Code 5 (Aland Is.)** |  |  |
| :--- | --- | --- |
| **Code** | **Primary Administrative Subdivision** | **Deleted** |
| 001 | Brändö |  |
| 002 | Eckerö |  |
| 003 | Finström |  |
| 004 | Föglö |  |
| 005 | Geta |  |
| 006 | Hammarland |  |
| 007 | Jomala |  |
| 008 | Kumlinge |  |
| 009 | Kökar |  |
| 010 | Lemland |  |
| 011 | Lumparland |  |
| 012 | Maarianhamina |  |
| 013 | Saltvik |  |
| 014 | Sottunga |  |
| 015 | Sund |  |
| 016 | Vårdö |  |
| 051 | Märket | Y |

| <a id="Enumeration_for_Country_Code_6_Alaska"></a>**Enumeration for Country Code 6 (Alaska)** |  |  |
| :--- | --- | --- |
| **Code** | **Primary Administrative Subdivision** |  |
| AK | Alaska |  |

| <a id="Enumeration_for_Country_Code_11_Andaman_and_Nicobar_Is"></a>**Enumeration for Country Code 11 (Andaman \& Nicobar Is.)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| AN | Andaman and Nicobar Islands (Union territory) |

Reference: [ISO 3166-2: India](#XL_ISO_3166_2_IN)

| <a id="Enumeration_for_Country_Code_15_Asiatic_Russia"></a>**Enumeration for Country Code 15 (Asiatic Russia)** |  |  |  |  |
| :--- | --- | --- | --- | --- |
| **Code** | **Primary Administrative Subdivision** | **Oblast #** | **CQ Zone** | **ITU Zone** |
| UO | Ust’-Ordynsky Autonomous Okrug - for contacts made before 2008-01-01 | 174 | 18 | 32 |
| AB | Aginsky Buryatsky Autonomous Okrug - for contacts made before 2008-03-01 | 175 | 18 | 33 |
| CB | Chelyabinsk (Chelyabinskaya oblast) | 165 | 17 | 30 |
| SV | Sverdlovskaya oblast | 154 | 17 | 30 |
| PM | Perm\` (Permskaya oblast) - for contacts made on or after 2005-12-01 | 140 | 17 | 30 |
| PM | Permskaya Kraj - for contacts made before 2005-12-01 | 140 | 17 | 30 |
| KP | Komi-Permyatsky Autonomous Okrug - for contacts made before 2005-12-01 | 141 | 17 | 30 |
| TO | Tomsk (Tomskaya oblast) | 158 | 18 | 30 |
| HM | Khanty-Mansyisky Autonomous Okrug | 162 | 17 | 21 |
| YN | Yamalo-Nenetsky Autonomous Okrug | 163 | 17 | 21 |
| TN | Tyumen' (Tyumenskaya oblast) | 161 | 17 | 30 |
| OM | Omsk (Omskaya oblast) | 146 | 17 | 30 |
| NS | Novosibirsk (Novosibirskaya oblast) | 145 | 18 | 31 |
| KN | Kurgan (Kurganskaya oblast) | 134 | 17 | 30 |
| OB | Orenburg (Orenburgskaya oblast) | 167 | S=16 T=17 | 30 |
| KE | Kemerovo (Kemerovskaya oblast) | 130 | 18 | 31 |
| BA | Republic of Bashkortostan | 84 | 16 | 30 |
| KO | Republic of Komi | 90 | 17 | 20 |
| AL | Altaysky Kraj | 99 | 18 | 31 |
| GA | Republic Gorny Altay | 100 | 18 | 31 |
| KK | Krasnoyarsk (Krasnoyarsk Kraj) | 103 | 18 | 32 |
| TM | Taymyr Autonomous Okrug - for contacts made before 2007-01-01 | 105 | 18 | 32 |
| HK | Khabarovsk (Khabarovsky Kraj) | 110 | 19 | 34 |
| EA | Yevreyskaya Autonomous Oblast | 111 | 19 | 33 |
| SL | Sakhalin (Sakhalinskaya oblast) | 153 | 19 | 34 |
| EV | Evenkiysky Autonomous Okrug - for contacts made before 2007-01-01 | 106 | 18 | 22 |
| MG | Magadan (Magadanskaya oblast) | 138 | 19 | 24 |
| AM | Amurskaya oblast | 112 | 19 | 33 |
| CK | Chukotka Autonomous Okrug | 139 | 19 | 26 |
| PK | Primorsky Kraj | 107 | 19 | 34 |
| BU | Republic of Buryatia | 85 | 18 | 32 |
| YA | Sakha (Yakut) Republic | 98 | 19 | 32 |
| IR | Irkutsk (Irkutskaya oblast) | 124 | 18 | 32 |
| CT | Zabaykalsky Kraj - referred to as Chita (Chitinskaya oblast) before 2008-03-01 | 166 | 18 | 33 |
| HA | Republic of Khakassia | 104 | 18 | 32 |
| KY | Koryaksky Autonomous Okrug - for contacts made before 2007-01-01 | 129 | 19 | 25 |
| TU | Republic of Tuva | 159 | 23 | 32 |
| KT | Kamchatka (Kamchatskaya oblast) | 128 | 19 | 35 |

| **Enumeration for Country Code 21 (Balearic Is.)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| IB | Balears |

Reference: [ISO 3166-2: Spain](#XL_ISO_3166_2_ES)

| **Enumeration for Country Code 27 (Belarus)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| MI | Minsk (Minskaya voblasts') |
| BR | Brest (Brestskaya voblasts') |
| HR | Grodno (Hrodzenskaya voblasts') |
| VI | Vitebsk (Vitsyebskaya voblasts') |
| MA | Mogilev (Mahilyowskaya voblasts') |
| HO | Gomel (Homyel'skaya voblasts') |
| HM | Horad Minsk |

| **Enumeration for Country Code 29 (Canary Is.)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| GC | Las Palmas |
| TF | Santa Cruz de Tenerife |

Reference: [ISO 3166-2: Spain](#XL_ISO_3166_2_ES)

| **Enumeration for Country Code 32 (Ceuta \& Melilla)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| CE | Ceuta |
| ML | Melilla |

Reference: [ISO 3166-2: Spain](#XL_ISO_3166_2_ES)

| **Enumeration for Country Code 50 (Mexico)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| COL | Colima |
| DF | Distrito Federal ([import-only](#Deprecation) replaced by CMX) |
| CMX | Ciudad de México |
| EMX | Estado de México ([import-only](#Deprecation)) |
| MEX | México |
| GTO | Guanajuato ([import-only](#Deprecation)) |
| GUA | Guanajuato |
| HGO | Hidalgo ([import-only](#Deprecation)) |
| HID | Hidalgo |
| JAL | Jalisco |
| MIC | Michoacán de Ocampo |
| MOR | Morelos |
| NAY | Nayarit |
| PUE | Puebla |
| QRO | Querétaro de Arteaga ([import-only](#Deprecation)) |
| QUE | Querétaro |
| TLX | Tlaxcala ([import-only](#Deprecation)) |
| TLA | Tlaxcala |
| VER | Veracruz de Ignacio de la Llave |
| AGS | Aguascalientes ([import-only](#Deprecation)) |
| AGU | Aguascalientes |
| BC | Baja California ([import-only](#Deprecation)) |
| BCN | Baja California |
| BCS | Baja California Sur |
| CHH | Chihuahua |
| COA | Coahuila de Zaragoza |
| DGO | Durango ([import-only](#Deprecation)) |
| DUR | Durango |
| NL | Nuevo Leon ([import-only](#Deprecation)) |
| NLE | Nuevo León |
| SLP | San Luis Potosí |
| SIN | Sinaloa |
| SON | Sonora |
| TMS | Tamaulipas ([import-only](#Deprecation)) |
| TAM | Tamaulipas |
| ZAC | Zacatecas |
| CAM | Campeche |
| CHS | Chiapas ([import-only](#Deprecation)) |
| CHP | Chiapas |
| GRO | Guerrero |
| OAX | Oaxaca |
| QTR | Quintana Roo ([import-only](#Deprecation)) |
| ROO | Quintana Roo |
| TAB | Tabasco |
| YUC | Yucatán |

Reference: [ISO 3166-2: Mexico](#XL_ISO_3166_2_MX)

| <a id="Enumeration_for_Country_Code_54_European_Russia"></a>**Enumeration for Country Code 54 (European Russia)** |  |  |  |  |
| :--- | --- | --- | --- | --- |
| **Code** | **Primary Administrative Subdivision** | **Oblast #** | **CQ Zone** | **ITU Zone** |
| SP | City of St. Petersburg | 169 | 16 | 29 |
| LO | Leningradskaya oblast | 136 | 16 | 29 |
| KL | Republic of Karelia | 88 | 16 | 19 |
| AR | Arkhangelsk (Arkhangelskaya oblast) | 113 | 16 | 19 |
| NO | Nenetsky Autonomous Okrug | 114 | 16 | 20 |
| VO | Vologda (Vologodskaya oblast) | 120 | 16 | 29 |
| NV | Novgorodskaya oblast | 144 | 16 | 29 |
| PS | Pskov (Pskovskaya oblast) | 149 | 16 | 29 |
| MU | Murmansk (Murmanskaya oblast) | 143 | 16 | 19 |
| MA | City of Moscow | 170 | 16 | 29 |
| MO | Moscowskaya oblast | 142 | 16 | 29 |
| OR | Oryel (Orlovskaya oblast) | 147 | 16 | 29 |
| LP | Lipetsk (Lipetskaya oblast) | 137 | 16 | 29 |
| TV | Tver' (Tverskaya oblast) | 126 | 16 | 29 |
| SM | Smolensk (Smolenskaya oblast) | 155 | 16 | 29 |
| YR | Yaroslavl (Yaroslavskaya oblast) | 168 | 16 | 29 |
| KS | Kostroma (Kostromskaya oblast) | 132 | 16 | 29 |
| TL | Tula (Tul'skaya oblast) | 160 | 16 | 29 |
| VR | Voronezh (Voronezhskaya oblast) | 121 | 16 | 29 |
| TB | Tambov (Tambovskaya oblast) | 157 | 16 | 29 |
| RA | Ryazan' (Ryazanskaya oblast) | 151 | 16 | 29 |
| NN | Nizhni Novgorod (Nizhegorodskaya oblast) | 122 | 16 | 29 |
| IV | Ivanovo (Ivanovskaya oblast) | 123 | 16 | 29 |
| VL | Vladimir (Vladimirskaya oblast) | 119 | 16 | 29 |
| KU | Kursk (Kurskaya oblast) | 135 | 16 | 29 |
| KG | Kaluga (Kaluzhskaya oblast) | 127 | 16 | 29 |
| BR | Bryansk (Bryanskaya oblast) | 118 | 16 | 29 |
| BO | Belgorod (Belgorodskaya oblast) | 117 | 16 | 29 |
| VG | Volgograd (Volgogradskaya oblast) | 156 | 16 | 29 |
| SA | Saratov (Saratovskaya oblast) | 152 | 16 | 29 |
| PE | Penza (Penzenskaya oblast) | 148 | 16 | 29 |
| SR | Samara (Samarskaya oblast) | 133 | 16 | 30 |
| UL | Ulyanovsk (Ulyanovskaya oblast) | 164 | 16 | 29 |
| KI | Kirov (Kirovskaya oblast) | 131 | 16 | 30 |
| TA | Republic of Tataria | 94 | 16 | 30 |
| MR | Republic of Marij-El | 91 | 16 | 29 |
| MD | Republic of Mordovia | 92 | 16 | 29 |
| UD | Republic of Udmurtia | 95 | 16 | 30 |
| CU | Republic of Chuvashia | 97 | 16 | 29 |
| KR | Krasnodar (Krasnodarsky Kraj) | 101 | 16 | 29 |
| KC | Republic of Karachaevo-Cherkessia | 109 | 16 | 29 |
| ST | Stavropol' (Stavropolsky Kraj) | 108 | 16 | 29 |
| KM | Republic of Kalmykia | 89 | 16 | 29 |
| SO | Republic of Northern Ossetia | 93 | 16 | 29 |
| RO | Rostov-on-Don (Rostovskaya oblast) | 150 | 16 | 29 |
| CN | Republic Chechnya | 96 | 16 | 29 |
| IN | Republic of Ingushetia | 96 | 16 | 29 |
| AO | Astrakhan' (Astrakhanskaya oblast) | 115 | 16 | 29 |
| DA | Republic of Daghestan | 86 | 16 | 29 |
| KB | Republic of Kabardino-Balkaria | 87 | 16 | 29 |
| AD | Republic of Adygeya | 102 | 16 | 29 |

| <a id="Enumeration_for_Country_Code_61_Franz_Josef_Land"></a>**Enumeration for Country Code 61 (Franz Josef Land)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| AR | Arkhangelsk (Arkhangelskaya oblast) |
| FJL | Franz Josef Land ([import-only](#Deprecation)) |

| <a id="Enumeration_for_Country_Code_70_Cuba"></a>**Enumeration for Country Code 70 (Cuba)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| 15 | Artemisa (province) |
| 09 | Camagüey (province) |
| 08 | Ciego de Ávila (province) |
| 06 | Cienfuegos (province) |
| 12 | Granma (province) |
| 14 | Guantánamo (province) |
| 11 | Holguín (province) |
| 99 | Isla de la Juventud (special municipality) |
| 03 | La Habana (province) |
| 10 | Las Tunas (province) |
| 04 | Matanzas (province) |
| 16 | Mayabeque (province) |
| 01 | Pinar del Río (province) |
| 07 | Sancti Spíritus (province) |
| 13 | Santiago de Cuba (province) |
| 05 | Villa Clara (province) |

Reference: [ISO 3166-2: Cuba](#XL_ISO_3166_2_CU)

| **Enumeration for Country Code 100 (Argentina)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| C | Capital federal (Buenos Aires City) |
| B | Buenos Aires Province |
| S | Santa Fe |
| H | Chaco |
| P | Formosa |
| X | Córdoba |
| N | Misiones |
| E | Entre Ríos |
| T | Tucumán |
| W | Corrientes |
| M | Mendoza |
| G | Santiago del Estero |
| A | Salta |
| J | San Juan |
| D | San Luis |
| K | Catamarca |
| F | La Rioja |
| Y | Jujuy |
| L | La Pampa |
| R | Río Negro |
| U | Chubut |
| Z | Santa Cruz |
| V | Tierra del Fuego |
| Q | Neuquén |

Reference: [ISO 3166-2: Argentina](#XL_ISO_3166_2_AR)

| **Enumeration for Country Code 108 (Brazil)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| ES | Espírito Santo |
| GO | Goiás |
| SC | Santa Catarina |
| SE | Sergipe |
| AL | Alagoas |
| AM | Amazonas |
| TO | Tocantins |
| AP | Amapá |
| PB | Paraíba |
| MA | Maranhão |
| RN | Rio Grande do Norte |
| PI | Piauí |
| DF | Distrito Federal |
| CE | Ceará |
| AC | Acre |
| MS | Mato Grosso do Sul |
| RR | Roraima |
| RO | Rondônia |
| RJ | Rio de Janeiro |
| SP | São Paulo |
| RS | Rio Grande do Sul |
| MG | Minas Gerais |
| PR | Paraná |
| BA | Bahia |
| PE | Pernambuco |
| PA | Pará |
| MT | Mato Grosso |

Reference: [ISO 3166-2: Brazil](#XL_ISO_3166_2_BR)

| <a id="Enumeration_for_Country_Code_110_Hawaii"></a>**Enumeration for Country Code 110 (Hawaii)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| HI | Hawaii |

| **Enumeration for Country Code 112 (Chile)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| II | Antofagasta ([import-only](#Deprecation)) |
| AN | Antofagasta |
| III | Atacama ([import-only](#Deprecation)) |
| AT | Atacama |
| I | Tarapacá ([import-only](#Deprecation)) |
| TA | Tarapacá |
| XV | Arica y Parinacota ([import-only](#Deprecation)) |
| AP | Arica y Parinacota |
| IV | Coquimbo ([import-only](#Deprecation)) |
| CO | Coquimbo |
| V | Valparaíso ([import-only](#Deprecation)) |
| VS | Valparaíso |
| RM | Region Metropolitana de Santiago |
| VI | Libertador General Bernardo O'Higgins ([import-only](#Deprecation)) |
| LI | Libertador General Bernardo O'Higgins |
| VII | Maule ([import-only](#Deprecation)) |
| ML | Maule |
| VIII | Bío-Bío ([import-only](#Deprecation)) |
| BI | Biobío |
| IX | La Araucanía ([import-only](#Deprecation)) |
| AR | La Araucanía |
| XIV | Los Ríos ([import-only](#Deprecation)) |
| LR | Los Ríos |
| X | Los Lagos ([import-only](#Deprecation)) |
| LL | Los Lagos |
| XI | Aisén del General Carlos Ibáñez del Campo<br>([import-only](#Deprecation)) |
| AI | Aisén del General Carlos Ibañez del Campo |
| XII | Magallanes ([import-only](#Deprecation)) |
| MA | Magallanes |
| NB | Ñuble |

Reference: [ISO 3166-2: Chile](#XL_ISO_3166_2_CL)

| <a id="Enumeration_for_Country_Code_118_Jan_Mayen"></a>**Enumeration for Country Code 118 (Jan Mayen)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| 22 | Jan Mayen |

Reference: [ISO 3166-2: Norway](#XL_ISO_3166_2_NO)

| <a id="Enumeration_for_Country_Code_126_Kaliningrad"></a>**Enumeration for Country Code 126 (Kaliningrad)** |  |  |  |  |
| :--- | --- | --- | --- | --- |
| **Code** | **Primary Administrative Subdivision** | **Oblast #** | **CQ Zone** | **ITU Zone** |
| KA | Kalingrad (Kaliningradskaya oblast) | 125 | 15 | 29 |

| **Enumeration for Country Code 132 (Paraguay)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| 16 | Alto Paraguay |
| 19 | Boquerón |
| 15 | Presidente Hayes |
| 13 | Amambay |
| 01 | Concepción ([import-only](#Deprecation)) |
| 1 | Concepción |
| 14 | Canindeyú |
| 02 | San Pedro ([import-only](#Deprecation)) |
| 2 | San Pedro |
| ASU | Asunción |
| 11 | Central |
| 03 | Cordillera ([import-only](#Deprecation)) |
| 3 | Cordillera |
| 09 | Paraguarí ([import-only](#Deprecation)) |
| 9 | Paraguarí |
| 06 | Caazapl ([import-only](#Deprecation)) |
| 6 | Caazapá |
| 05 | Caeguazú ([import-only](#Deprecation)) |
| 5 | Caeguazú |
| 04 | Guairá ([import-only](#Deprecation)) |
| 4 | Guairá |
| 08 | Miaiones ([import-only](#Deprecation)) |
| 8 | Misiones |
| 12 | Ñeembucú |
| 10 | Alto Paraná |
| 07 | Itapua ([import-only](#Deprecation)) |
| 7 | Itapúa |

Reference: [ISO 3166-2: Paraguay](#XL_ISO_3166_2_PY)

| <a id="Enumeration_for_Country_Code_137_Republic_of_Korea"></a>**Enumeration for Country Code 137 (Republic of Korea)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| A | Seoul (Seoul Teugbyeolsi) |
| N | Inchon (Incheon Gwang'yeogsi) |
| D | Kangwon-do (Gang 'weondo) |
| C | Kyunggi-do (Gyeonggido) |
| E | Choongchungbuk-do (Chungcheongbugdo) |
| F | Choongchungnam-do (Chungcheongnamdo) |
| R | Taejon (Daejeon Gwang'yeogsi) |
| M | Cheju-do (Jejudo) |
| G | Chollabuk-do (Jeonrabugdo) |
| H | Chollanam-do (Jeonranamdo) |
| Q | Kwangju (Gwangju Gwang'yeogsi) |
| K | Kyungsangbuk-do (Gyeongsangbugdo) |
| L | Kyungsangnam-do (Gyeongsangnamdo) |
| B | Pusan (Busan Gwang'yeogsi) |
| P | Taegu (Daegu Gwang'yeogsi) |
| S | Ulsan (Ulsan Gwanq'yeogsi) |
| T | Sejong |
| IS | Special Island |

| <a id="Enumeration_for_Country_Code_138_Kure_Island"></a>**Enumeration for Country Code 138 (Kure Island)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| KI | Kure Island |

| <a id="Enumeration_for_Country_Code_142_Lakshadweep_Is"></a>**Enumeration for Country Code 142 (Lakshadweep Is.)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| LD | Lakshadweep (Union territory) |

Reference: [ISO 3166-2: India](#XL_ISO_3166_2_IN)

| **Enumeration for Country Code 144 (Uruguay)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| MO | Montevideo |
| CA | Canelones |
| SJ | San José |
| CO | Colonia |
| SO | Soriano |
| RN | Río Negro |
| PA | Paysandú |
| SA | Salto |
| AR | Artigas |
| FD | Florida |
| FS | Flores |
| DU | Durazno |
| TA | Tacuarembó |
| RV | Rivera |
| MA | Maldonado |
| LA | Lavalleja |
| RO | Rocha |
| TT | Treinta y Tres |
| CL | Cerro Largo |

Reference: [ISO 3166-2: Uruguay](#XL_ISO_3166_2_UY)

| <a id="Enumeration_for_Country_Code_147_Lord_Howe_Is"></a>**Enumeration for Country Code 147 (Lord Howe Is)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| LH | Lord Howe Is |

| <a id="Enumeration_for_Country_Code_148_Venezuela"></a>**Enumeration for Country Code 148 (Venezuela)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| AM | Amazonas |
| AN | Anzoátegui |
| AP | Apure |
| AR | Aragua |
| BA | Barinas |
| BO | Bolívar |
| CA | Carabobo |
| CO | Cojedes |
| DA | Delta Amacuro |
| DC | Distrito Capital |
| FA | Falcón |
| GU | Guárico |
| LA | Lara |
| ME | Mérida |
| MI | Miranda |
| MO | Monagas |
| NE | Nueva Esparta |
| PO | Portuguesa |
| SU | Sucre |
| TA | Táchira |
| TR | Trujillo |
| VA | Vargas |
| YA | Yaracuy |
| ZU | Zulia |

| **Enumeration for Country Code 149 (Azores)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| AC | Açores |

| **Enumeration for Country Code 150 (Australia)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| ACT | Australian Capital Territory |
| NSW | New South Wales |
| VIC | Victoria |
| QLD | Queensland |
| SA | South Australia |
| WA | Western Australia |
| TAS | Tasmania |
| NT | Northern Territory |

| <a id="Enumeration_for_Country_Code_151_Malyj_Visotskij"></a>**Enumeration for Country Code 151 (Malyj Vysotskij)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| LO | Leningradskaya Oblast |
| MV | Malyj Vysotskij ([import-only](#Deprecation)) |

| <a id="Enumeration_for_Country_Code_153_Macquarie_Is"></a>**Enumeration for Country Code 153 (Macquarie Is)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| MA | Macquarie Is |

| **Enumeration for Country Code 163 (Papua New Guinea)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| NCD | National Capital District (Port Moresby) |
| CPM | Central |
| CPK | Chimbu |
| EHG | Eastern Highlands |
| EBR | East New Britain |
| ESW | East Sepik |
| EPW | Enga |
| GPK | Gulf |
| MPM | Madang |
| MRL | Manus |
| MBA | Milne Bay |
| MPL | Morobe |
| NIK | New Ireland |
| NPP | Northern |
| NSA | North Solomons ([import-only](#Deprecation)) |
| NSB | Bougainville |
| SAN | West Sepik |
| SHM | Southern Highlands |
| WPD | Western |
| WHM | Western Highlands |
| WBR | West New Britain ([import-only](#Deprecation)) |
| WBK | West New Britain |
| HLA | Hela |
| JWK | Jiwaka |

Reference: [ISO 3166-2: Papua New Guinea](#XL_ISO_3166_2_PG)

| <a id="Enumeration_for_Country_Code_170_New_Zealand"></a>**Enumeration for Country Code 170 (New Zealand)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| AUK | Auckland |
| BOP | Bay of Plenty |
| NTL | Northland |
| WKO | Waikato |
| GIS | Gisborne |
| HKB | Hawke's Bay |
| MWT | Manawatū-Whanganui |
| TKI | Taranaki |
| WGN | Greater Wellington |
| CAN | Canterbury |
| MBH | Marlborough |
| NSN | Nelson |
| TAS | Tasman |
| WTC | West Coast |
| OTA | Otago |
| STL | Southland |

Reference: [ISO 3166-2: New Zealand](#XL_ISO_3166_2_NZ)

| <a id="Enumeration_for_Country_Code_177_Minami_Torishima"></a>**Enumeration for Country Code 177 (Minami Torishima)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| MT | Minami Torishima |

| **Enumeration for Country Code 192 (Ogasawara)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| O | Ogasawara |

| **Enumeration for Country Code 206 (Austria)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| **Vienna (Wien)** |  |
| WC | Wien |
| **Salzburg** |  |
| HA | Hallein |
| JO | St. Johann |
| SC | Salzburg |
| SL | Salzburg-Land |
| TA | Tamsweg |
| ZE | Zell Am See |
| **Lower Austria (Niederösterreich)** |  |
| AM | Amstetten |
| BL | Bruck/Leitha |
| BN | Baden |
| GD | Gmünd |
| GF | Gänserndorf |
| HL | Hollabrunn |
| HO | Horn |
| KO | Korneuburg |
| KR | Krems-Region |
| KS | Krems |
| LF | Lilienfeld |
| MD | Mödling |
| ME | Melk |
| MI | Mistelbach |
| NK | Neunkirchen |
| PC | St. Pölten |
| PL | St. Pölten-Land |
| SB | Scheibbs |
| SW | Schwechat |
| TU | Tulln |
| WB | Wr.Neustadt-Bezirk |
| WN | Wr.Neustadt |
| WT | Waidhofen/Thaya |
| WU | Wien-Umgebung |
| WY | Waidhofen/Ybbs |
| ZT | Zwettl |
| **Burgenland** |  |
| EC | Eisenstadt |
| EU | Eisenstadt-Umgebung |
| GS | Güssing |
| JE | Jennersdorf |
| MA | Mattersburg |
| ND | Neusiedl/See |
| OP | Oberpullendorf |
| OW | Oberwart |
| **Upper Austria (Oberösterreich)** |  |
| BR | Braunau/Inn |
| EF | Eferding |
| FR | Freistadt |
| GM | Gmunden |
| GR | Grieskirchen |
| KI | Kirchdorf |
| LC | Linz |
| LL | Linz-Land |
| PE | Perg |
| RI | Ried/Innkreis |
| RO | Rohrbach |
| SD | Schärding |
| SE | Steyr-Land |
| SR | Steyr |
| UU | Urfahr |
| VB | Vöcklabruck |
| WE | Wels |
| WL | Wels-Land |
| **Styria (Steiermark)** |  |
| BA | Bad Aussee - for contacts made before 2012/01/01 |
| BM | Bruck/Mur - for contacts made before 2013/01/01 |
| BM | Bruck-Mürzzuschlag - for contacts made on or after 2013/01/01 |
| DL | Deutschlandsberg |
| FB | Feldbach - for contacts made before 2013/01/01 |
| FF | Fürstenfeld - for contacts made before 2013/01/01 |
| GB | Gröbming |
| GC | Graz |
| GU | Graz-Umgebung |
| HB | Hartberg - for contacts made before 2013/01/01 |
| HF | Hartberg-Fürstenfeld - for contacts made on or after 2013/01/01 |
| JU | Judenburg - for contacts made before 2012/01/01 |
| KF | Knittelfeld - for contacts made before 2012/01/01 |
| LB | Leibnitz |
| LE | Leoben |
| LI | Liezen |
| LN | Leoben-Land |
| MT | Murtal - for contacts made on or after 2012/01/01 |
| MU | Murau |
| MZ | Mürzzuschlag - for contacts made before 2013/01/01 |
| RA | Radkersburg - for contacts made before 2013/01/01 |
| SO | Südoststeiermark - for contacts made on or after 2013/01/01 |
| VO | Voitsberg |
| WZ | Weiz |
| **Tyrol (Tirol)** |  |
| IC | Innsbruck |
| IL | Innsbruck-Land |
| IM | Imst |
| KB | Kitzbühel |
| KU | Kufstein |
| LA | Landeck |
| LZ | Lienz |
| RE | Reutte |
| SZ | Schwaz |
| **Carinthia (Kärnten)** |  |
| FE | Feldkirchen |
| HE | Hermagor |
| KC | Klagenfurt |
| KL | Klagenfurt-Land |
| SP | Spittal/Drau |
| SV | St.Veit/Glan |
| VI | Villach |
| VK | Völkermarkt |
| VL | Villach-Land |
| WO | Wolfsberg |
| **Vorarlberg** |  |
| BC | Bregenz |
| BZ | Bludenz |
| DO | Dornbirn |
| FK | Feldkirch |

| **Enumeration for Country Code 209 (Belgium)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| AN | Antwerpen |
| BR | Brussels |
| BW | Brabant Wallon |
| HT | Hainaut |
| LB | Limburg |
| LG | Liêge |
| NM | Namur |
| LU | Luxembourg |
| OV | Oost-Vlaanderen |
| VB | Vlaams Brabant |
| WV | West-Vlaanderen |

| **Enumeration for Country Code 212 (Bulgaria)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| **Burgas** |  |
| BU | Burgas |
| SL | Sliven |
| YA | Yambol (Jambol) |
| **City of Sofia** |  |
| SO | Sofija Grad |
| **Hashkovo** |  |
| HA | Haskovo |
| KA | Kărdžali |
| SZ | Stara Zagora |
| **Plovdiv** |  |
| PA | Pazardžik |
| PD | Plovdiv |
| SM | Smoljan |
| **Sofia** |  |
| BL | Blagoevgrad |
| KD | Kjustendil |
| PK | Pernik |
| SF | Sofija (Sofia) |
| **Loveč** |  |
| GA | Gabrovo |
| LV | Loveč (Lovech) |
| PL | Pleven |
| VT | Veliko Tărnovo |
| **Montanta** |  |
| MN | Montana |
| VD | Vidin |
| VR | Vraca |
| **Ruse** |  |
| RZ | Razgrad |
| RS | Ruse |
| SS | Silistra |
| TA | Tărgovište |
| **Varna** |  |
| DO | Dobrič |
| SN | Šumen |
| VN | Varna |

| **Enumeration for Country Code 214 (Corsica)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| 2A | Corse-du-Sud |
| 2B | Haute-Corse |

| **Enumeration for Country Code 221 (Denmark)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| 015 | Koebenhavns amt |
| 020 | Frederiksborg amt |
| 025 | Roskilde amt |
| 030 | Vestsjaellands amt |
| 035 | Storstrøm amt (Storstroems) |
| 040 | Bornholms amt |
| 042 | Fyns amt |
| 050 | Sínderjylland amt (Sydjyllands) |
| 055 | Ribe amt |
| 060 | Vejle amt |
| 065 | Ringkøbing amt (Ringkoebing) |
| 070 | Århus amt (Aarhus) |
| 076 | Viborg amt |
| 080 | Nordjyllands amt |
| 101 | Copenhagen City |
| 147 | Frederiksberg |

| **Enumeration for Country Code 224 (Finland)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| **Turku-Pori (Turun ja Porin lääni)** |  |
| 100 | Somero |
| 102 | Alastaro |
| 103 | Askainen |
| 104 | Aura |
| 105 | Dragsfjärd |
| 106 | Eura |
| 107 | Eurajoki |
| 108 | Halikko |
| 109 | Harjavalta |
| 110 | Honkajoki |
| 111 | Houtskari |
| 112 | Huittinen |
| 115 | Iniö |
| 116 | Jämijärvi |
| 117 | Kaarina |
| 119 | Kankaanpää |
| 120 | Karinainen |
| 122 | Karvia |
| 123 | Äetsä |
| 124 | Kemiö |
| 126 | Kiikala |
| 128 | Kiikoinen |
| 129 | Kisko |
| 130 | Kiukainen |
| 131 | Kodisjoki |
| 132 | Kokemäki |
| 133 | Korppoo |
| 134 | Koski tl |
| 135 | Kullaa |
| 136 | Kustavi |
| 137 | Kuusjoki |
| 138 | Köyliö |
| 139 | Laitila |
| 140 | Lappi |
| 141 | Lavia |
| 142 | Lemu |
| 143 | Lieto |
| 144 | Loimaa |
| 145 | Loimaan kunta |
| 147 | Luvia |
| 148 | Marttila |
| 149 | Masku |
| 150 | Mellilä |
| 151 | Merikarvia |
| 152 | Merimasku |
| 154 | Mietoinen |
| 156 | Muurla |
| 157 | Mynämäki |
| 158 | Naantali |
| 159 | Nakkila |
| 160 | Nauvo |
| 161 | Noormarkku |
| 162 | Nousiainen |
| 163 | Oripää |
| 164 | Paimio |
| 165 | Parainen |
| 167 | Perniö |
| 168 | Pertteli |
| 169 | Piikkiö |
| 170 | Pomarkku |
| 171 | Pori |
| 172 | Punkalaidun |
| 173 | Pyhäranta |
| 174 | Pöytyä |
| 175 | Raisio |
| 176 | Rauma |
| 178 | Rusko |
| 179 | Rymättylä |
| 180 | Salo |
| 181 | Sauvo |
| 182 | Siikainen |
| 183 | Suodenniemi |
| 184 | Suomusjärvi |
| 185 | Säkylä |
| 186 | Särkisalo |
| 187 | Taivassalo |
| 188 | Tarvasjoki |
| 189 | Turku |
| 190 | Ulvila |
| 191 | Uusikaupunki |
| 192 | Vahto |
| 193 | Vammala |
| 194 | Vampula |
| 195 | Vehmaa |
| 196 | Velkua |
| 198 | Västanfjärd |
| 199 | Yläne |
| **Uudenmaa (Uudenmaan lääni)** |  |
| 201 | Artjärvi |
| 202 | Askola |
| 204 | Espoo |
| 205 | Hanko |
| 206 | Helsinki |
| 207 | Hyvinkää |
| 208 | Inkoo |
| 209 | Järvenpää |
| 210 | Karjaa |
| 211 | Karjalohja |
| 212 | Karkkila |
| 213 | Kauniainen |
| 214 | Kerava |
| 215 | Kirkkonummi |
| 216 | Lapinjärvi |
| 217 | Liljendal |
| 218 | Lohjan kaupunki |
| 220 | Loviisa |
| 221 | Myrskylä |
| 222 | Mäntsälä |
| 223 | Nummi-Pusula |
| 224 | Nurmijärvi |
| 225 | Orimattila |
| 226 | Pernaja |
| 227 | Pohja |
| 228 | Pornainen |
| 229 | Porvoo |
| 231 | Pukkila |
| 233 | Ruotsinpyhtää |
| 234 | Sammatti |
| 235 | Sipoo |
| 236 | Siuntio |
| 238 | Tammisaari |
| 241 | Tuusula |
| 242 | Vantaa |
| 243 | Vihti |
| **Haeme (Hämeen lääni)** |  |
| 301 | Asikkala |
| 303 | Forssa |
| 304 | Hattula |
| 305 | Hauho |
| 306 | Hausjärvi |
| 307 | Hollola |
| 308 | Humppila |
| 309 | Hämeenlinna |
| 310 | Janakkala |
| 311 | Jokioinen |
| 312 | Juupajoki |
| 313 | Kalvola |
| 314 | Kangasala |
| 315 | Hämeenkoski |
| 316 | Kuhmalahti |
| 318 | Kuru |
| 319 | Kylmäkoski |
| 320 | Kärkölä |
| 321 | Lahti |
| 322 | Lammi |
| 323 | Lempäälä |
| 324 | Loppi |
| 325 | Luopioinen |
| 326 | Längelmäki |
| 327 | Mänttä |
| 328 | Nastola |
| 329 | Nokia |
| 330 | Orivesi |
| 331 | Padasjoki |
| 332 | Pirkkala |
| 333 | Pälkäne |
| 334 | Renko |
| 335 | Riihimäki |
| 336 | Ruovesi |
| 337 | Sahalahti |
| 340 | Tammela |
| 341 | Tampere |
| 342 | Toijala |
| 344 | Tuulos |
| 345 | Urjala |
| 346 | Valkeakoski |
| 347 | Vesilahti |
| 348 | Viiala |
| 349 | Vilppula |
| 350 | Virrat |
| 351 | Ylöjärvi |
| 352 | Ypäjä |
| 353 | Hämeenkyrö |
| 354 | Ikaalinen |
| 355 | Kihniö |
| 356 | Mouhijärvi |
| 357 | Parkano |
| 358 | Viljakkala |
| **Mikkeli (Mikkelin lääni)** |  |
| 402 | Enonkoski |
| 403 | Hartola |
| 404 | Haukivuori |
| 405 | Heinola |
| 407 | Heinävesi |
| 408 | Hirvensalmi |
| 409 | Joroinen |
| 410 | Juva |
| 411 | Jäppilä |
| 412 | Kangaslampi |
| 413 | Kangasniemi |
| 414 | Kerimäki |
| 415 | Mikkeli |
| 417 | Mäntyharju |
| 418 | Pertunmaa |
| 419 | Pieksämäki |
| 420 | Pieksänmaa |
| 421 | Punkaharju |
| 422 | Puumala |
| 423 | Rantasalmi |
| 424 | Ristiina |
| 425 | Savonlinna |
| 426 | Savonranta |
| 427 | Sulkava |
| 428 | Sysmä |
| **Kymi (Kymen lääni)** |  |
| 502 | Elimäki |
| 503 | Hamina |
| 504 | Iitti |
| 505 | Imatra |
| 506 | Jaala |
| 507 | Joutseno |
| 509 | Kotka |
| 510 | Kouvola |
| 511 | Kuusankoski |
| 513 | Lappeenranta |
| 514 | Lemi |
| 515 | Luumäki |
| 516 | Miehikkälä |
| 518 | Parikkala |
| 519 | Pyhtää |
| 520 | Rautjärvi |
| 521 | Ruokolahti |
| 522 | Saari |
| 523 | Savitaipale |
| 525 | Suomenniemi |
| 526 | Taipalsaari |
| 527 | Uukuniemi |
| 528 | Valkeala |
| 530 | Virolahti |
| 531 | Ylämaa |
| 532 | Anjalankoski |
| **Keski-Suomi (Keski-Suomen lääni), Vaasa (Vaasan lääni)** |  |
| 601 | Alahärmä |
| 602 | Alajärvi |
| 603 | Alavus |
| 604 | Evijärvi |
| 605 | Halsua |
| 606 | Hankasalmi |
| 607 | Himanka |
| 608 | Ilmajoki |
| 609 | Isojoki |
| 610 | Isokyrö |
| 611 | Jalasjärvi |
| 612 | Joutsa |
| 613 | Jurva |
| 614 | Jyväskylä |
| 615 | Jyväskylän mlk |
| 616 | Jämsä |
| 617 | Jämsänkoski |
| 619 | Kannonkoski |
| 620 | Kannus |
| 621 | Karijoki |
| 622 | Karstula |
| 623 | Kaskinen |
| 624 | Kauhajoki |
| 625 | Kauhava |
| 626 | Kaustinen |
| 627 | Keuruu |
| 628 | Kinnula |
| 629 | Kivijärvi |
| 630 | Kokkola |
| 632 | Konnevesi |
| 633 | Korpilahti |
| 634 | Korsnäs |
| 635 | Kortesjärvi |
| 636 | Kristiinankaupunki |
| 637 | Kruunupyy |
| 638 | Kuhmoinen |
| 639 | Kuortane |
| 640 | Kurikka |
| 641 | Kyyjärvi |
| 642 | Kälviä |
| 643 | Laihia |
| 644 | Lappajärvi |
| 645 | Lapua |
| 646 | Laukaa |
| 647 | Lehtimäki |
| 648 | Leivonmäki |
| 649 | Lestijärvi |
| 650 | Lohtaja |
| 651 | Luhanka |
| 652 | Luoto |
| 653 | Maalahti |
| 654 | Maksamaa |
| 655 | Multia |
| 656 | Mustasaari |
| 657 | Muurame |
| 658 | Nurmo |
| 659 | Närpiö |
| 660 | Oravainen |
| 661 | Perho |
| 662 | Peräseinäjoki |
| 663 | Petäjävesi |
| 664 | Pietarsaari |
| 665 | Pedersöre |
| 666 | Pihtipudas |
| 668 | Pylkönmäki |
| 669 | Saarijärvi |
| 670 | Seinäjoki |
| 671 | Soini |
| 672 | Sumiainen |
| 673 | Suolahti |
| 675 | Teuva |
| 676 | Toholampi |
| 677 | Toivakka |
| 678 | Töysä |
| 679 | Ullava |
| 680 | Uurainen |
| 681 | Uusikaarlepyy |
| 682 | Vaasa |
| 683 | Veteli |
| 684 | Viitasaari |
| 685 | Vimpeli |
| 686 | Vähäkyrö |
| 687 | Vöyri |
| 688 | Ylihärmä |
| 689 | Ylistaro |
| 690 | Ähtäri |
| 692 | Äänekoski |
| **Kuopio (Kuopion lääni), Pohjois-Karjala (Pohjois-Karjalan lääni)** |  |
| 701 | Eno |
| 702 | Iisalmi |
| 703 | Ilomantsi |
| 704 | Joensuu |
| 705 | Juankoski |
| 706 | Juuka |
| 707 | Kaavi |
| 708 | Karttula |
| 709 | Keitele |
| 710 | Kesälahti |
| 711 | Kiihtelysvaara |
| 712 | Kitee |
| 713 | Kiuruvesi |
| 714 | Kontiolahti |
| 715 | Kuopio |
| 716 | Lapinlahti |
| 717 | Leppävirta |
| 718 | Lieksa |
| 719 | Liperi |
| 720 | Maaninka |
| 721 | Nilsiä |
| 722 | Nurmes |
| 723 | Outokumpu |
| 724 | Pielavesi |
| 725 | Polvijärvi |
| 726 | Pyhäselkä |
| 727 | Rautalampi |
| 728 | Rautavaara |
| 729 | Rääkkylä |
| 730 | Siilinjärvi |
| 731 | Sonkajärvi |
| 732 | Suonenjoki |
| 733 | Tervo |
| 734 | Tohmajärvi |
| 735 | Tuupovaara |
| 736 | Tuusniemi |
| 737 | Valtimo |
| 738 | Varkaus |
| 739 | Varpaisjärvi |
| 740 | Vehmersalmi |
| 741 | Vesanto |
| 742 | Vieremä |
| 743 | Värtsilä |
| **Oulu (Oulun lääni)** |  |
| 801 | Alavieska |
| 802 | Haapajärvi |
| 803 | Haapavesi |
| 804 | Hailuoto |
| 805 | Haukipudas |
| 806 | Hyrynsalmi |
| 807 | Ii |
| 808 | Kajaani |
| 810 | Kalajoki |
| 811 | Kempele |
| 812 | Kestilä |
| 813 | Kiiminki |
| 814 | Kuhmo |
| 815 | Kuivaniemi |
| 816 | Kuusamo |
| 817 | Kärsämäki |
| 818 | Liminka |
| 819 | Lumijoki |
| 820 | Merijärvi |
| 821 | Muhos |
| 822 | Nivala |
| 823 | Oulainen |
| 824 | Oulu |
| 825 | Oulunsalo |
| 826 | Paltamo |
| 827 | Pattijoki |
| 828 | Piippola |
| 829 | Pudasjärvi |
| 830 | Pulkkila |
| 831 | Puolanka |
| 832 | Pyhäjoki |
| 833 | Pyhäjärvi |
| 834 | Pyhäntä |
| 835 | Raahe |
| 836 | Rantsila |
| 837 | Reisjärvi |
| 838 | Ristijärvi |
| 839 | Ruukki |
| 840 | Sievi |
| 841 | Siikajoki |
| 842 | Sotkamo |
| 843 | Suomussalmi |
| 844 | Taivalkoski |
| 846 | Tyrnävä |
| 847 | Utajärvi |
| 848 | Vaala |
| 849 | Vihanti |
| 850 | Vuolijoki |
| 851 | Yli-Ii |
| 852 | Ylikiiminki |
| 853 | Ylivieska |
| **Lappi (Lapin lääni)** |  |
| 901 | Enontekiö |
| 902 | Inari |
| 903 | Kemi |
| 904 | Keminmaa |
| 905 | Kemijärvi |
| 907 | Kittilä |
| 908 | Kolari |
| 909 | Muonio |
| 910 | Pelkosenniemi |
| 911 | Pello |
| 912 | Posio |
| 913 | Ranua |
| 914 | Rovaniemi |
| 915 | Rovaniemen mlk |
| 916 | Salla |
| 917 | Savukoski |
| 918 | Simo |
| 919 | Sodankylä |
| 920 | Tervola |
| 921 | Tornio |
| 922 | Utsjoki |
| 923 | Ylitornio |

| **Enumeration for Country Code 225 (Sardinia)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| **Sardinia (Sardegna)** |  |
| CA | Cagliari |
| CI | Carbonia-Iglesias ([import-only](#Deprecation) replaced by SU) |
| SU | Sud Sardegna |
| MD | Medio Campidano ([import-only](#Deprecation)) |
| NU | Nuoro |
| OG | Ogliastra |
| OR | Oristano |
| OT | Olbia-Tempio |
| SS | Sassari |
| VS | MedioCampidano |

Reference: [ISO 3166-2: Italy](#XL_ISO_3166_2_IT)

| **Enumeration for Country Code 227 (France)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| 01 | Ain |
| 02 | Aisne |
| 03 | Allier |
| 04 | Alpes-de-Haute-Provence |
| 05 | Hautes-Alpes |
| 06 | Alpes-Maritimes |
| 07 | Ardèche |
| 08 | Ardennes |
| 09 | Ariège |
| 10 | Aube |
| 11 | Aude |
| 12 | Aveyron |
| 13 | Bouches-du-Rhône |
| 14 | Calvados |
| 15 | Cantal |
| 16 | Charente |
| 17 | Charente-Maritime |
| 18 | Cher |
| 19 | Corrèze |
| 21 | Côte-d'Or |
| 22 | Côtes-d'Armor |
| 23 | Creuse |
| 24 | Dordogne |
| 25 | Doubs |
| 26 | Drôme |
| 27 | Eure |
| 28 | Eure-et-Loir |
| 29 | Finistère |
| 30 | Gard |
| 31 | Haute-Garonne |
| 32 | Gers |
| 33 | Gironde |
| 34 | Hérault |
| 35 | Ille-et-Vilaine |
| 36 | Indre |
| 37 | Indre-et-Loire |
| 38 | Isère |
| 39 | Jura |
| 40 | Landes |
| 41 | Loir-et-Cher |
| 42 | Loire |
| 43 | Haute-Loire |
| 44 | Loire-Atlantique |
| 45 | Loiret |
| 46 | Lot |
| 47 | Lot-et-Garonne |
| 48 | Lozère |
| 49 | Maine-et-Loire |
| 50 | Manche |
| 51 | Marne |
| 52 | Haute-Marne |
| 53 | Mayenne |
| 54 | Meurthe-et-Moselle |
| 55 | Meuse |
| 56 | Morbihan |
| 57 | Moselle |
| 58 | Nièvre |
| 59 | Nord |
| 60 | Oise |
| 61 | Orne |
| 62 | Pas-de-Calais |
| 63 | Puy-de-Dôme |
| 64 | Pyrénées-Atlantiques |
| 65 | Hautes-Pyrénées |
| 66 | Pyrénées-Orientales |
| 67 | Bas-Rhin |
| 68 | Haut-Rhin |
| 69 | Rhône |
| 70 | Haute-Saône |
| 71 | Saône-et-Loire |
| 72 | Sarthe |
| 73 | Savoie |
| 74 | Haute-Savoie |
| 75 | Paris |
| 76 | Seine-Maritime |
| 77 | Seine-et-Marne |
| 78 | Yvelines |
| 79 | Deux-Sèvres |
| 80 | Somme |
| 81 | Tarn |
| 82 | Tarn-et-Garonne |
| 83 | Var |
| 84 | Vaucluse |
| 85 | Vendée |
| 86 | Vienne |
| 87 | Haute-Vienne |
| 88 | Vosges |
| 89 | Yonne |
| 90 | Territoire de Belfort |
| 91 | Essonne |
| 92 | Hauts-de-Seine |
| 93 | Seine-Saint-Denis |
| 94 | Val-de-Marne |
| 95 | Val-d'Oise |

Reference: [ISO 3166-2: France](#XL_ISO_3166_2_FR)

| **Enumeration for Country Code 230 (Fed. Rep. Of Germany)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| BB | Brandenburg |
| BE | Berlin |
| BW | Baden-Württemberg |
| BY | Bayern |
| HB | Bremen |
| HE | Hessen |
| HH | Hamburg |
| MV | Mecklenburg-Vorpommern |
| NI | Niedersachsen |
| NW | Nordrhein-Westfalen |
| RP | Rheinland-Pfalz |
| SL | Saarland |
| SH | Schleswig-Holstein |
| SN | Sachsen |
| ST | Sachsen-Anhalt |
| TH | Thüringen |

Reference: [ISO 3166-2: Germany](#XL_ISO_3166_2_DE)

| **Enumeration for Country Code 239 (Hungary)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| GY | Gyõr (Gyõr-Moson-Sopron) |
| VA | Vas |
| ZA | Zala |
| KO | Komárom (Komárom-Esztergom) |
| VE | Veszprém |
| BA | Baranya |
| SO | Somogy |
| TO | Tolna |
| FE | Fejér |
| BP | Budapest |
| HE | Heves |
| NG | Nógrád |
| PE | Pest |
| SZ | Szolnok (Jász-Nagykun-Szolnok) |
| BE | Békés |
| BN | Bács-Kiskun |
| CS | Csongrád |
| BO | Borsod (Borsod-Abaúj-Zemplén) |
| HB | Hajdú-Bihar |
| SA | Szabolcs (Szabolcs-Szatmár-Bereg) |

| **Enumeration for Country Code 245 (Ireland)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| CW | Carlow (Ceatharlach) |
| CN | Cavan (An Cabhán) |
| CE | Clare (An Clár) |
| C | Cork (Corcaigh) ([import-only](#Deprecation)) |
| CO | Cork (Corcaigh) |
| DL | Donegal (Dún na nGall) |
| D | Dublin (Baile Áth Cliath) |
| G | Galway (Gaillimh) |
| KY | Kerry (Ciarraí) |
| KE | Kildare (Cill Dara) |
| KK | Kilkenny (Cill Chainnigh) |
| LS | Laois (Laois) |
| LM | Leitrim (Liatroim) |
| LK | Limerick (Luimneach) |
| LD | Longford (An Longfort) |
| LH | Louth (Lú) |
| MO | Mayo (Maigh Eo) |
| MH | Meath (An Mhí) |
| MN | Monaghan (Muineachán) |
| OY | Offaly (Uíbh Fhailí) |
| RN | Roscommon (Ros Comáin) |
| SO | Sligo (Sligeach) |
| TA | Tipperary (Tiobraid Árann) |
| WD | Waterford (Port Láirge) |
| WH | Westmeath (An Iarmhí) |
| WX | Wexford (Loch Garman) |
| WW | Wicklow (Cill Mhantáin) |

Reference: [ISO 3166-2: Ireland](#XL_ISO_3166_2_EI)

| **Enumeration for Country Code 248 (Italy)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| **Liguria** |  |
| GE | Genova |
| IM | Imperia |
| SP | La Spezia |
| SV | Savona |
| **Piedmont (Piemonte)** |  |
| AL | Alessandria |
| AT | Asti |
| BI | Biella |
| CN | Cuneo |
| NO | Novara |
| TO | Torino |
| VB | Verbano Cusio Ossola |
| VC | Vercelli |
| **Aosta Valley (Valle D'Aosta)** |  |
| AO | Aosta |
| **Lombardy (Lombardia)** |  |
| BG | Bergamo |
| BS | Brescia |
| CO | Como |
| CR | Cremona |
| LC | Lecco |
| LO | Lodi |
| MB | Monza e Brianza |
| MN | Mantova |
| MI | Milano |
| PV | Pavia |
| SO | Sondrio |
| VA | Varese |
| **Veneto** |  |
| BL | Belluno |
| PD | Padova |
| RO | Rovigo |
| TV | Treviso |
| VE | Venezia |
| VR | Verona |
| VI | Vicenza |
| **Trentino-South Tyrol (Trentino-Alto Adige)** |  |
| BZ | Bolzano |
| TN | Trento |
| **Friuli-Venezia Giulia** |  |
| GO | Gorizia |
| PN | Pordenone |
| TS | Trieste |
| UD | Udine |
| **Emilia Romagna** |  |
| BO | Bologna |
| FE | Ferrara |
| FO | Forlì ([import-only](#Deprecation)) |
| FC | Forlì-Cesena |
| MO | Modena |
| PR | Parma |
| PC | Piacenza |
| RA | Ravenna |
| RE | Reggio Emilia |
| RN | Rimini |
| **Tuscany (Toscana)** |  |
| AR | Arezzo |
| FI | Firenze |
| GR | Grosseto |
| LI | Livorno |
| LU | Lucca |
| MS | Massa Carrara |
| PT | Pistoia |
| PI | Pisa |
| PO | Prato |
| SI | Siena |
| **Abruzzo** |  |
| CH | Chieti |
| AQ | L'Aquila |
| PE | Pescara |
| TE | Teramo |
| **Marche** |  |
| AN | Ancona |
| AP | Ascoli Piceno |
| FM | Fermo |
| MC | Macerata |
| PS | Pesaro e Urbino ([import-only](#Deprecation)) |
| PU | Pesaro e Urbino |
| **Basilicata** |  |
| MT | Matera |
| PZ | Potenza |
| **Puglia** |  |
| BA | Bari |
| BT | Barletta-Andria-Trani |
| BR | Brindisi |
| FG | Foggia |
| LE | Lecce |
| TA | Taranto |
| **Calabria** |  |
| CZ | Catanzaro |
| CS | Cosenza |
| KR | Crotone |
| RC | Reggio Calabria |
| VV | Vibo Valentia |
| **Campania** |  |
| AV | Avellino |
| BN | Benevento |
| CE | Caserta |
| NA | Napoli |
| SA | Salerno |
| **Molise** |  |
| IS | Isernia |
| CB | Campobasso |
| **Latium (Lazio)** |  |
| FR | Frosinone |
| LT | Latina |
| RI | Rieti |
| RM | Roma |
| VT | Viterbo |
| **Umbria** |  |
| PG | Perugia |
| TR | Terni |
| **Sicliy (Sicilia)** |  |
| AG | Agrigento |
| CL | Caltanissetta |
| CT | Catania |
| EN | Enna |
| ME | Messina |
| PA | Palermo |
| RG | Ragusa |
| SR | Siracusa |
| TP | Trapani |

| <a id="Enumeration_for_Country_Code_259_Svalbard"></a>**Enumeration for Country Code 259 (Svalbard)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| 21 | Svalbard |

Reference: [ISO 3166-2: Norway](#XL_ISO_3166_2_NO)

| <a id="Enumeration_for_Country_Code_266_Norway"></a>**Enumeration for Country Code 266 (Norway)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| 42 | Agder |
| 34 | Innlandet |
| 15 | Møre og Romsdal |
| 18 | Nordland |
| 03 | Oslo |
| 11 | Rogaland |
| 54 | Troms og Finnmark |
| 50 | Trøndelag |
| 38 | Vestfold og Telemark |
| 46 | Vestland |
| 30 | Viken |

Reference: [ISO 3166-2: Norway](#XL_ISO_3166_2_NO)

| **Enumeration for Country Code 256 (Madeira Is.)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| MD | Madeira |

| **Enumeration for Country Code 263 (Netherlands)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| DR | Drenthe |
| FR | Fryslân |
| GR | Groningen |
| NB | Noord-Brabant |
| OV | Overijssel |
| ZH | Zuid-Holland |
| FL | Flevoland |
| GD | Gelderland ([import-only](#Deprecation)) |
| GE | Gelderland |
| LB | Limburg ([import-only](#Deprecation)) |
| LI | Limburg |
| NH | Noord-Holland |
| UT | Utrecht |
| ZL | Zeeland ([import-only](#Deprecation)) |
| ZE | Zeeland |

Reference: [ISO 3166-2: Netherlands](#XL_ISO_3166_2_NL)

| **Enumeration for Country Code 269 (Poland)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| Z | Zachodnio-Pomorskie |
| F | Pomorskie |
| P | Kujawsko-Pomorskie |
| B | Lubuskie |
| W | Wielkopolskie |
| J | Warminsko-Mazurskie |
| O | Podlaskie |
| R | Mazowieckie |
| D | Dolnoslaskie |
| U | Opolskie |
| C | Lodzkie |
| S | Swietokrzyskie |
| K | Podkarpackie |
| L | Lubelskie |
| G | Slaskie |
| M | Malopolskie |

| **Enumeration for Country Code 272 (Portugal)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| AV | Aveiro |
| BJ | Beja |
| BR | Braga |
| BG | Bragança |
| CB | Castelo Branco |
| CO | Coimbra |
| EV | Evora |
| FR | Faro |
| GD | Guarda |
| LR | Leiria |
| LX | Lisboa |
| PG | Portalegre |
| PT | Porto |
| SR | Santarem |
| ST | Setubal |
| VC | Viana do Castelo |
| VR | Vila Real |
| VS | Viseu |

| **Enumeration for Country Code 275 (Romania)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| AR | Arad |
| CS | Caraș-Severin |
| HD | Hunedoara |
| TM | Timiș |
| BU | Bucureşti (Bucure'ti) ([import-only](#Deprecation)) |
| B | București |
| IF | Ilfov |
| BR | Brăila |
| CT | Constanța |
| GL | Galați |
| TL | Tulcea |
| VN | Vrancea |
| AB | Alba |
| BH | Bihor |
| BN | Bistrița-Năsăud |
| CJ | Cluj |
| MM | Maramureș |
| SJ | Sălaj |
| SM | Satu Mare |
| BV | Brașov |
| CV | Covasna |
| HR | Harghita |
| MS | Mureș |
| SB | Sibiu |
| AG | Argeș |
| DJ | Dolj |
| GJ | Gorj |
| MH | Mehedinți |
| OT | Olt |
| VL | Vâlcea |
| BC | Bacău |
| BT | Botoșani |
| IS | Iași |
| NT | Neamț |
| SV | Suceava |
| VS | Vaslui |
| BZ | Buzău |
| CL | Călărași |
| DB | Dâmbovița |
| GR | Giurgiu |
| IL | Ialomița |
| PH | Prahova |
| TR | Teleorman |

Reference: [ISO 3166-2: Romania](#XL_ISO_3166_2_RO)

| **Enumeration for Country Code 281 (Spain)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| AV | Ávila |
| BU | Burgos |
| C | A Coruña |
| LE | León |
| LO | La Rioja |
| LU | Lugo |
| O | Asturias |
| OU | Ourense ([import-only](#Deprecation)) |
| OR | Ourense |
| P | Palencia |
| PO | Pontevedra |
| S | Cantabria |
| SA | Salamanca |
| SG | Segovia |
| SO | Soria |
| VA | Valladolid |
| ZA | Zamora |
| BI | Bizkaia |
| HU | Huesca |
| NA | Navarra |
| SS | Gipuzkoa |
| TE | Teruel |
| VI | Álava |
| Z | Zaragoza |
| B | Barcelona |
| GI | Girona |
| L | Lleida |
| T | Tarragona |
| BA | Badajoz |
| CC | Cáceres |
| CR | Ciudad Real |
| CU | Cuenca |
| GU | Guadalajara |
| M | Madrid |
| TO | Toledo |
| A | Alicante |
| AB | Albacete |
| CS | Castellón |
| MU | Murcia |
| V | València |
| AL | Almeria |
| CA | Cádiz |
| CO | Córdoba |
| GR | Granada |
| H | Huelva |
| J | Jaén |
| MA | Málaga |
| SE | Sevilla |

Reference: [ISO 3166-2: Spain](#XL_ISO_3166_2_ES)

| **Enumeration for Country Code 284 (Sweden)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| AB | Stockholms län |
| I | Gotlands län |
| BD | Norrbottens län |
| AC | Västerbottens län |
| X | Gävleborgs län |
| Z | Jämtlands län |
| Y | Västernorrlands län |
| W | Dalarnas län |
| S | Värmlands län |
| O | Västra Götalands län |
| T | Örebro län |
| E | Östergötlands län |
| D | Södermanlands län |
| C | Uppsala län |
| U | Västmanlands län |
| N | Hallands län |
| K | Blekinge län |
| F | Jönköpings län |
| H | Kalmar län |
| G | Kronobergs län |
| M | Skåne län |

Reference: [ISO 3166-2: Sweden](#XL_ISO_3166_2_SE)

| **Enumeration for Country Code 287 (Switzerland)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| AG | Aargau |
| AR | Appenzell Ausserrhoden |
| AI | Appenzell Innerrhoden |
| BL | Basel Landschaft |
| BS | Basel Stadt |
| BE | Bern |
| FR | Freiburg / Fribourg |
| GE | Genf / Genève |
| GL | Glarus |
| GR | Graubuenden / Grisons |
| JU | Jura |
| LU | Luzern |
| NE | Neuenburg / Neuchâtel |
| NW | Nidwalden |
| OW | Obwalden |
| SH | Schaffhausen |
| SZ | Schwyz |
| SO | Solothurn |
| SG | St. Gallen |
| TI | Tessin / Ticino |
| TG | Thurgau |
| UR | Uri |
| VD | Waadt / Vaud |
| VS | Wallis / Valais |
| ZH | Zuerich |
| ZG | Zug |

| <a id="Enumeration_for_Country_Code_288_Ukraine"></a>**Enumeration for Country Code 288 (Ukraine)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| SU | Sums'ka Oblast' |
| TE | Ternopil's'ka Oblast' |
| CH | Cherkas'ka Oblast' |
| ZA | Zakarpats'ka Oblast' |
| DN | Dnipropetrovs'ka Oblast' |
| OD | Odes'ka Oblast' |
| HE | Khersons'ka Oblast' |
| PO | Poltavs'ka Oblast' |
| DO | Donets'ka Oblast' |
| RI | Rivnens'ka Oblast' |
| HA | Kharkivs'ka Oblast' |
| LU | Luhans'ka Oblast' |
| VI | Vinnyts'ka Oblast' |
| VO | Volyos'ka Oblast' |
| ZP | Zaporiz'ka Oblast' |
| CR | Chernihivs'ka Oblast' |
| IF | Ivano-Frankivs'ka Oblast' |
| HM | Khmel'nyts'ka Oblast' |
| KV | Kyïv |
| KO | Kyivs'ka Oblast' |
| KI | Kirovohrads'ka Oblast' |
| LV | L'vivs'ka Oblast' |
| ZH | Zhytomyrs'ka Oblast' |
| CN | Chernivets'ka Oblast' |
| NI | Mykolaivs'ka Oblast' |
| KR | Respublika Krym |
| SL | Sevastopol' |

| <a id="Enumeration_for_Country_Code_291_United_States"></a>**Enumeration for Country Code 291 (United States)** |  |  |  |
| :--- | --- | --- | --- |
| **Code** | **Primary Administrative Subdivision** | **CQ Zone** | **ITU Zone** |
| CT | Connecticut | 05 | 08 |
| ME | Maine | 05 | 08 |
| MA | Massachusetts | 05 | 08 |
| NH | New Hampshire | 05 | 08 |
| RI | Rhode Island | 05 | 08 |
| VT | Vermont | 05 | 08 |
| NJ | New Jersey | 05 | 08 |
| NY | New York | 05 | 08 |
| DE | Delaware | 05 | 08 |
| DC | District of Columbia | 05 | 08 |
| MD | Maryland | 05 | 08 |
| PA | Pennsylvania | 05 | 08 |
| AL | Alabama | 04 | 08 |
| FL | Florida | 05 | 08 |
| GA | Georgia | 05 | 08 |
| KY | Kentucky | 04 | 08 |
| NC | North Carolina | 04 | 08 |
| SC | South Carolina | 05 | 08 |
| TN | Tennessee | 04 | 07/08 |
| VA | Virginia | 05 | 08 |
| AR | Arkansas | 04 | 07/08 |
| LA | Louisiana | 04 | 07/08 |
| MS | Mississippi | 04 | 07/08 |
| NM | New Mexico | 04 | 07 |
| OK | Oklahoma | 04 | 07 |
| TX | Texas | 04 | 07 |
| CA | California | 03 | 06 |
| AZ | Arizona | 03 | 06/07 |
| ID | Idaho | 03 | 06 |
| MT | Montana | 04 | 06/07 |
| NV | Nevada | 03 | 06 |
| OR | Oregon | 03 | 06 |
| UT | Utah | 03 | 06/07 |
| WA | Washington | 03 | 06 |
| WY | Wyoming | 04 | 07 |
| MI | Michigan | 04 | 07/08 |
| OH | Ohio | 04 | 08 |
| WV | West Virginia | 05 | 08 |
| IL | Illinois | 04 | 07/08 |
| IN | Indiana | 04 | 08 |
| WI | Wisconsin | 04 | 07/08 |
| CO | Colorado | 04 | 07 |
| IA | Iowa | 04 | 07 |
| KS | Kansas | 04 | 07 |
| MN | Minnesota | 04 | 07/08 |
| MO | Missouri | 04 | 07/08 |
| NE | Nebraska | 04 | 07 |
| ND | North Dakota | 04 | 07 |
| SD | South Dakota | 04 | 07 |

| <a id="Enumeration_for_Country_Code_318_China"></a>**Enumeration for Country Code 318 (China)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| AH | Anhui |
| BJ | Beijing |
| CQ | Chongqing |
| FJ | Fujian |
| GD | Guangdong |
| GS | Gansu |
| GX | Guangxi Zhuangzu |
| GZ | Guizhou |
| HA | Henan |
| HB | Hubei |
| HE | Hebei |
| HI | Hainan |
| HL | Heilongjiang |
| HN | Hunan |
| JL | Jilin |
| JS | Jiangsu |
| JX | Jiangxi |
| LN | Liaoning |
| NM | Nei Mongol |
| NX | Ningxia Huizu |
| QH | Qinghai |
| SC | Sichuan |
| SD | Shandong |
| SH | Shanghai |
| SN | Shaanxi |
| SX | Shanxi |
| TJ | Tianjin |
| XJ | Xinjiang Uygur |
| XZ | Xizang |
| YN | Yunnan |
| ZJ | Zhejiang |

| <a id="Enumeration_for_Country_Code_324_India"></a>**Enumeration for Country Code 324 (India)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| AP | Andhra Pradesh (state) |
| AR | Arunāchal Pradesh (state) |
| AS | Assam (state) |
| BR | Bihār (state) |
| CH | Chandīgarh (Union territory) |
| CG | Chhattīsgarh (state) |
| DD | Damān and Diu (Union territory) |
| DL | Delhi (Union territory) |
| DN | Dādra and Nagar Haveli (Union territory) |
| GA | Goa (state) |
| GJ | Gujarāt (state) |
| HR | Haryāna (state) |
| HP | Himāchal Pradesh (state) |
| JK | Jammu and Kashmīr (Union territory) |
| JH | Jhārkhand (state) |
| KA | Karnātaka (state) |
| KL | Kerala (state) |
| LA | Ladākh (Union territory) |
| MP | Madhya Pradesh (state) |
| MH | Mahārāshtra (state) |
| MN | Manipur (state) |
| ML | Meghālaya (state) |
| MZ | Mizoram (state) |
| NL | Nāgāland (state) |
| OD | Odisha (state) |
| PY | Puducherry (Union territory) |
| PB | Punjab (state) |
| RJ | Rājasthān (state) |
| SK | Sikkim (state) |
| TN | Tamil Nādu (state) |
| TG | Telangāna (state) |
| TR | Tripura (state) |
| UP | Uttar Pradesh (state) |
| UK | Uttarākhand (state) |
| WB | West Bengal (state) |

Reference: [ISO 3166-2: India](#XL_ISO_3166_2_IN)\
\
Notes:

- ISO 3166-2: India merges codes DD and DN into DH but the above list reflects the [ARSI](#XL_ARSI) website's lists of codes for their [VU-DX Contest](#XL_ARSI_VU_DX_Contest).
- ISO 3166-2: India has Telangāna as code TS but the above list reflects the [ARSI](#XL_ARSI) website's code TG for their [VU-DX Contest](#XL_ARSI_VU_DX_Contest).

| <a id="Enumeration_for_Country_Code_339_Japan"></a>**Enumeration for Country Code 339 (Japan)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| **Kanto** |  |
| 12 | Chiba |
| 16 | Gunma |
| 14 | Ibaraki |
| 11 | Kanagawa |
| 13 | Saitama |
| 15 | Tochigi |
| 10 | Tokyo |
| 17 | Yamanashi |
| **Tokai** |  |
| 20 | Aichi |
| 19 | Gifu |
| 21 | Mie |
| 18 | Shizuoka |
| **Kansai** |  |
| 27 | Hyogo |
| 22 | Kyoto |
| 24 | Nara |
| 25 | Osaka |
| 23 | Shiga |
| 26 | Wakayama |
| **Chugoku** |  |
| 35 | Hiroshima |
| 31 | Okayama |
| 32 | Shimane |
| 34 | Tottori |
| 33 | Yamaguchi |
| **Shikoku** |  |
| 38 | Ehime |
| 36 | Kagawa |
| 39 | Kochi |
| 37 | Tokushima |
| **Kyushu** |  |
| 40 | Fukuoka |
| 46 | Kagoshima |
| 43 | Kumamoto |
| 45 | Miyazaki |
| 42 | Nagasaki |
| 44 | Oita |
| 47 | Okinawa |
| 41 | Saga |
| **Tohoku** |  |
| 04 | Akita |
| 02 | Aomori |
| 07 | Fukushima |
| 03 | Iwate |
| 06 | Miyagi |
| 05 | Yamagata |
| **Hokkaido** |  |
| 01 | Hokkaido |
| **Hokuriku** |  |
| 29 | Fukui |
| 30 | Ishikawa |
| 28 | Toyama |
| **Shin'estu** |  |
| 09 | Nagano |
| 08 | Niigata |

| **Enumeration for Country Code 375 (Philippines)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| **Southern Tagalog** |  |
| AUR | Aurora |
| BTG | Batangas |
| CAV | Cavite |
| LAG | Laguna |
| MAD | Marinduque |
| MDC | Mindoro Occidental |
| MDR | Mindoro Oriental |
| PLW | Palawan |
| QUE | Quezon |
| RIZ | Rizal |
| ROM | Romblon |
| **Ilocos** |  |
| ILN | Ilocos Norte |
| ILS | Ilocos Sur |
| LUN | La Union |
| PAN | Pangasinan |
| **Cagayan Valley** |  |
| BTN | Batanes |
| CAG | Cagayan |
| ISA | Isabela |
| NUV | Nueva Vizcaya |
| QUI | Quirino |
| **Cordillera Administrative Region** |  |
| ABR | Abra |
| APA | Apayao |
| BEN | Benguet |
| IFU | Ifugao |
| KAL | Kalinga |
| MOU | Mountain Province |
| **Central Luzon** |  |
| BAN | Bataan |
| BUL | Bulacan |
| NUE | Nueva Ecija |
| PAM | Pampanga |
| TAR | Tarlac |
| ZMB | Zambales |
| **Bicol** |  |
| ALB | Albay |
| CAN | Camarines Norte |
| CAS | Camarines Sur |
| CAT | Catanduanes |
| MAS | Masbate |
| SOR | Sorsogon |
| **Eastern Visayas** |  |
| BIL | Biliran |
| EAS | Eastern Samar |
| LEY | Leyte |
| NSA | Northern Samar |
| SLE | Southern Leyte |
| WSA | Western Samar |
| **Western Visayas** |  |
| AKL | Aklan |
| ANT | Antique |
| CAP | Capiz |
| GUI | Guimaras |
| ILI | Iloilo |
| NEC | Negros Occidental |
| **Central Visayas** |  |
| BOH | Bohol |
| CEB | Cebu |
| NER | Negros Oriental |
| SIG | Siquijor |
| **Zamboanga Peninsular (Western Mindanao)** |  |
| ZAN | Zamboanga del Norte |
| ZAS | Zamboanga del Sur |
| ZSI | Zamboanga Sibugay |
| **Soccsksargen (Central Mindanao)** |  |
| NCO | Cotabato |
| SUK | Sultan Kudarat |
| SAR | Sarangani |
| SCO | South Cotabato |
| **Autonomous Region in Muslim Mindanao** |  |
| BAS | Basilan |
| LAS | Lanao del Sur |
| MAG | Maguindanao |
| SLU | Sulu |
| TAW | Tawi-Tawi |
| **Northern Mindanao** |  |
| LAN | Lanao del Norte |
| BUK | Bukidnon |
| CAM | Camiguin |
| MSC | Misamis Occidental |
| MSR | Misamis Oriental |
| **Davao (Southern Mindanao)** |  |
| COM | Davao de Oro |
| DAV | Davao del Norte |
| DAS | Davao del Sur |
| DAO | Davao Oriental |
| **CARAGA** |  |
| AGN | Agusan del Norte |
| AGS | Agusan del Sur |
| SUN | Surigao del Norte |
| SUR | Surigao del Sur |

Reference: [ISO 3166-2: Philippines](#XL_ISO_3166_2_PH)

| <a id="Enumeration_for_Country_Code_386_Taiwan"></a>**Enumeration for Country Code 386 (Taiwan)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| CHA | Changhua (county) |
| CYI | Chiayi (city) |
| CYQ | Chiayi (county) |
| HSZ | Hsinchu (city) |
| HSQ | Hsinchu (county) |
| HUA | Hualien (county) |
| KHH | Kaohsiung (special municipality) |
| KEE | Keelung (city) |
| KIN | Kinmen (county) |
| LIE | Lienchiang (county) |
| MIA | Miaoli (county) |
| NAN | Nantou (county) |
| NWT | New Taipei (special municipality) |
| PEN | Penghu (county) |
| PIF | Pingtung (county) |
| TXG | Taichung (special municipality) |
| TNN | Tainan (special municipality) |
| TPE | Taipei (special municipality) |
| TTT | Taitung (county) |
| TAO | Taoyuan (special municipality) |
| ILA | Yilan (county) |
| YUN | Yunlin (county) |

| **Enumeration for Country Code 497 (Croatia)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| 01 | Zagrebačka županija |
| 02 | Krapinsko-Zagorska županija |
| 03 | Sisačko-Moslavačka županija |
| 04 | Karlovačka županija |
| 05 | Varaždinska županija |
| 06 | Koprivničko-Križevačka županija |
| 07 | Bjelovarsko-Bilogorska županija |
| 08 | Primorsko-Goranska županija |
| 09 | Ličko-Senjska županija |
| 10 | Virovitičko-Podravska županija |
| 11 | Požeško-Slavonska županija |
| 12 | Brodsko-Posavska županija |
| 13 | Zadarska županija |
| 14 | Osječko-Baranjska županija |
| 15 | Šibensko-Kninska županija |
| 16 | Vukovarsko-Srijemska županija |
| 17 | Splitsko-Dalmatinska županija |
| 18 | Istarska županija |
| 19 | Dubrovačko-Neretvanska županija |
| 20 | Međimurska županija |
| 21 | Grad Zagreb |

| **Enumeration for Country Code 503 (Czech Republic)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| **Prague (Praha)** |  |
| APA | Praha 1 |
| APB | Praha 2 |
| APC | Praha 3 |
| APD | Praha 4 |
| APE | Praha 5 |
| APF | Praha 6 |
| APG | Praha 7 |
| APH | Praha 8 |
| API | Praha 9 |
| APJ | Praha 10 |
| **Central Bohemia (Středoceský kraj)** |  |
| BBN | Benesov |
| BBE | Beroun |
| BKD | Kladno |
| BKO | Kolin |
| BKH | Kutna Hora |
| BME | Melnik |
| BMB | Mlada Boleslav |
| BNY | Nymburk |
| BPZ | Praha zapad |
| BPV | Praha vychod |
| BPB | Pribram |
| BRA | Rakovnik |
| **Southern Bohemia (Jihočeský kraj)** |  |
| CBU | Ceske Budejovice |
| CCK | Cesky Krumlov |
| CJH | Jindrichuv Hradec |
| CPE | Pelhrimov |
| CPI | Pisek |
| CPR | Prachatice |
| CST | Strakonice |
| CTA | Tabor |
| **Western Bohemia (Západocesky kraj)** |  |
| DDO | Domazlice |
| DCH | Cheb |
| DKV | Karlovy Vary |
| DKL | Klatovy |
| DPM | Plzen mesto |
| DPJ | Plzen jih |
| DPS | Plzen sever |
| DRO | Rokycany |
| DSO | Sokolov |
| DTA | Tachov |
| **Northern Bohemia (Severoceaky kraj)** |  |
| ECL | Ceska Lipa |
| EDE | Decin |
| ECH | Chomutov |
| EJA | Jablonec n. Nisou |
| ELI | Liberec |
| ELT | Litomerice |
| ELO | Louny |
| EMO | Most |
| ETE | Teplice |
| EUL | Usti nad Labem |
| **Eastern Bohemia (Vychodocesky kraj)** |  |
| FHB | Havlickuv Brod |
| FHK | Hradec Kralove |
| FCR | Chrudim |
| FJI | Jicin |
| FNA | Nachod |
| FPA | Pardubice |
| FRK | Rychn n. Kneznou |
| FSE | Semily |
| FSV | Svitavy |
| FTR | Trutnov |
| FUO | Usti nad Orlici |
| **Southern Moravia (Jihomoravský kraj)** |  |
| GBL | Blansko |
| GBM | Brno mesto |
| GBV | Brno venkov |
| GBR | Breclav |
| GHO | Hodonin |
| GJI | Jihlava |
| GKR | Kromeriz |
| GPR | Prostejov |
| GTR | Trebic |
| GUH | Uherske Hradiste |
| GVY | Vyskov |
| GZL | Zlin |
| GZN | Znojmo |
| GZS | Zdar nad Sazavou |
| **Northern Moravia (Soveromoravsky kraj)** |  |
| HBR | Bruntal |
| HFM | Frydek-Mistek |
| HJE | Jesenik |
| HKA | Karvina |
| HNJ | Novy Jicin |
| HOL | Olomouc |
| HOP | Opava |
| HOS | Ostrava |
| HPR | Prerov |
| HSU | Sumperk |
| HVS | Vsetin |

| **Enumeration for Country Code 504 (Slovak Republic)** |  |
| :--- | --- |
| **Code** | **Primary Administrative Subdivision** |
| **Bratislava (Bratislavský kraj)** |  |
| BAA | Bratislava 1 |
| BAB | Bratislava 2 |
| BAC | Bratislava 3 |
| BAD | Bratislava 4 |
| BAE | Bratislava 5 |
| MAL | Malacky |
| PEZ | Pezinok |
| SEN | Senec |
| **Trnava (Trnavský kraj)** |  |
| DST | Dunajska Streda |
| GAL | Galanta |
| HLO | Hlohovec |
| PIE | Piestany |
| SEA | Senica |
| SKA | Skalica |
| TRN | Trnava |
| **Trencin (Trenčiansky kraj)** |  |
| BAN | Banovce n. Bebr. |
| ILA | Ilava |
| MYJ | Myjava |
| NMV | Nove Mesto n. Vah |
| PAR | Partizanske |
| PBY | Povazska Bystrica |
| PRI | Prievidza |
| PUC | Puchov |
| TNC | Trencin |
| **Nitra (Nitrianaky kraj)** |  |
| KOM | Komarno |
| LVC | Levice |
| NIT | Nitra |
| NZA | Nove Zamky |
| SAL | Sala |
| TOP | Topolcany |
| ZMO | Zlate Moravce |
| **Zilina (Žilinský kraj)** |  |
| BYT | Bytca |
| CAD | Cadca |
| DKU | Dolny Kubin |
| KNM | Kysucke N. Mesto |
| LMI | Liptovsky Mikulas |
| MAR | Martin |
| NAM | Namestovo |
| RUZ | Ruzomberok |
| TTE | Turcianske Teplice |
| TVR | Tvrdosin |
| ZIL | Zilina |
| **Banska Bystrica (Banskobystrický kraj)** |  |
| BBY | Banska Bystrica |
| BST | Banska Stiavnica |
| BRE | Brezno |
| DET | Detva |
| KRU | Krupina |
| LUC | Lucenec |
| POL | Poltar |
| REV | Revuca |
| RSO | Rimavska Sobota |
| VKR | Velky Krtis |
| ZAR | Zarnovica |
| ZIH | Ziar nad Hronom |
| ZVO | Zvolen |
| **Kosice (Košický kraj)** |  |
| GEL | Gelnica |
| KEA | Kosice 1 |
| KEB | Kosice 2 |
| KEC | Kosice 3 |
| KED | Kosice 4 |
| KEO | Kosice-okolie |
| MIC | Michalovce |
| ROZ | Roznava |
| SOB | Sobrance |
| SNV | Spisska Nova Ves |
| TRE | Trebisov |
| **Presov (Prešovský kraj)** |  |
| BAR | Bardejov |
| HUM | Humenne |
| KEZ | Kezmarok |
| LEV | Levoca |
| MED | Medzilaborce |
| POP | Poprad |
| PRE | Presov |
| SAB | Sabinov |
| SNI | Snina |
| SLU | Stara Lubovna |
| STR | Stropkov |
| SVI | Svidnik |
| VRT | Vranov nad Toplou |

#### **III.B.13.** <a id="Propagation_Mode_Enumeration"></a>**Propagation Mode Enumeration**

| **Enumeration** | **Description** |
| ---: | ---: |
| AS | Aircraft Scatter |
| AUE | Aurora-E |
| AUR | Aurora |
| BS | Back scatter |
| ECH | EchoLink |
| EME | Earth-Moon-Earth |
| ES | Sporadic E |
| F2 | F2 Reflection |
| FAI | Field Aligned Irregularities |
| GWAVE | Ground Wave |
| INTERNET | Internet-assisted |
| ION | Ionoscatter |
| IRL | IRLP |
| LOS | Line of Sight (includes transmission through obstacles such as walls) |
| MS | Meteor scatter |
| RPT | Terrestrial or atmospheric repeater or transponder |
| RS | Rain scatter |
| SAT | Satellite |
| TEP | Trans-equatorial |
| TR | Tropospheric ducting |

The following examples show some recommendations for representing VHF voice communications using the [MODE](#QSO_Field_MODE), [SUBMODE](#QSO_Field_SUBMODE), and [PROP\_MODE](#QSO_Field_PROP_MODE) fields.

FM voice unassisted (direct RF to RF) transmission by unspecified propagation mode:

`<MODE:2>FM`

FM voice unassisted (direct RF to RF) transmission by line of sight:

`<MODE:2>FM <PROP_MODE:3>LOS`

FM voice transmission to C4FM repeater, gateway, hotspot, or similar:

`<MODE:2>FM <PROP_MODE:3>RPT`

DMR voice unassisted (direct RF to RF) transmission by line of sight:

`<MODE:12>DIGITALVOICE <SUBMODE:3>DMR <PROP_MODE:3>LOS`

C4FM voice transmission to C4FM repeater, gateway, hotspot, or similar:

`<MODE:12>DIGITALVOICE <SUBMODE:4>C4FM <PROP_MODE:3>RPT`

#### **III.B.14.** <a id="QSLMedium_Enumeration"></a>**QSL Medium Enumeration**

| **Medium** | **Description** |
| :--- | :--- |
| CARD | QSO confirmation via paper QSL card |
| EQSL | QSO confirmation via [eQSL.cc](http://www.eqsl.cc/) |
| LOTW | QSO confirmation via [ARRL Logbook of the World](http://www.arrl.org/lotw/) |

#### **III.B.15.** <a id="QSLRcvd_Enumeration"></a>**QSL Rcvd Enumeration**

| **Status** | **Meaning** | **Description** |
| :--- | :--- | :--- |
| Y | yes (confirmed) | an incoming QSL card has been received<br>the QSO has been confirmed by the online service |
| N | no | an incoming QSL card has not been received<br>the QSO has not been confirmed by the online service |
| R | requested | the [logging station](#QSO_Field_STATION_CALLSIGN) has requested a QSL card<br>the [logging station](#QSO_Field_STATION_CALLSIGN) has requested the QSO be uploaded to the online service |
| I | ignore or invalid |  |
| V  ([import-only](#Deprecation)) | verified | DXCC award credit granted for the QSL card - instead use<br>`<`[`CREDIT_GRANTED`](#QSO_Field_CREDIT_GRANTED)`:39>DXCC:card,DXCC_BAND:card,DXCC_MODE:card`<br>DXCC credit granted for the LoTW confirmation - instead use `<`[`CREDIT_GRANTED`](#QSO_Field_CREDIT_GRANTED)`:39>DXCC:lotw,DXCC_BAND:lotw,DXCC_MODE:lotw` |

#### **III.B.16.** <a id="QSLSent_Enumeration"></a>**QSL Sent Enumeration**

| **Status** | **Meaning** | **Description** |
| :--- | :--- | :--- |
| Y | yes | an outgoing QSL card has been sent<br>the QSO has been uploaded to, and accepted by, the online service |
| N | no | do not send an outgoing QSL card<br>do not upload the QSO to the online service |
| R | requested | the contacted station has requested a QSL card<br>the contacted station has requested the QSO be uploaded to the online service |
| Q | queued | an outgoing QSL card has been selected to be sent<br>a QSO has been selected to be uploaded to the online service |
| I | ignore or invalid |  |

#### **III.B.17.** <a id="QSLVia_Enumeration"></a>**QSL Via Enumeration**

| **Via** | **Description** |
| :--- | :--- |
| B | bureau |
| D | direct |
| E | electronic |
| M  ([import-only](#Deprecation)) | manager  ([import-only](#Deprecation)) |

#### **III.B.18.** <a id="QSOComplete_Enumeration"></a>**QSO Complete Enumeration**

| **Abbreviation** | **Meaning** |
| :--- | :--- |
| Y | yes |
| N | no |
| NIL | not heard |
| ? | uncertain |

#### **III.B.19.** <a id="QSODownloadStatus_Enumeration"></a>**QSO Download Status Enumeration**

| **Status** | **Description** |
| :--- | :--- |
| Y | the QSO has been downloaded from the online service |
| N | the QSO has not been downloaded from the online service |
| I | ignore or invalid |

#### **III.B.20.** <a id="QSOUploadStatus_Enumeration"></a>**QSO Upload Status Enumeration**

| **Status** | **Description** |
| :--- | :--- |
| Y | the QSO has been uploaded to, and accepted by, the online service |
| N | do not upload the QSO to the online service |
| M | the QSO has been modified since being uploaded to the online service |

#### **III.B.21.** <a id="Region_Enumeration"></a>**Region Enumeration**

| **Region Entity Code** | **DXCC Entity Code** | **Region** | **Prefix** | **Applicability** | **Start Date** | **End Date** |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| NONE |  | Not within a WAE or CQ region that is within a DXCC entity |  |  |  |  |
| IV | 206 | ITU Vienna | 4U1V | [CQ](#XL_CQ_WAZ_LIST), [WAE](#XL_DARC) |  |  |
| AI | 248 | African Italy | IG9 | [CQ](#XL_CQ_WAZ_LIST) |  |  |
| SY | 248 | Sicily | IT9 | [CQ](#XL_CQ_WAZ_LIST), [WAE](#XL_DARC) |  |  |
| BI | 259 | Bear Island | JW/B | [CQ](#XL_CQ_WAZ_LIST), [WAE](#XL_DARC) |  |  |
| SI | 279 | Shetland Islands | GM/S | [CQ](#XL_CQ_WAZ_LIST), [WAE](#XL_DARC) |  |  |
| KO | 296 | Kosovo | YU8 | [CQ](#XL_CQ_WAZ_LIST), [WAE](#XL_DARC) |  | 2012-09-11 |
| KO | 0 | Kosovo | Z6 | [CQ](#XL_CQ_WAZ_LIST), [WAE](#XL_DARC) | 2012-09-12 | 2018-01-20 |
| KO | 522 | Kosovo | Z6 | [CQ](#XL_CQ_WAZ_LIST), [WAE](#XL_DARC) | 2018-01-21 |  |
| ET | 390 | European Turkey | TA1 | [CQ](#XL_CQ_WAZ_LIST), [WAE](#XL_DARC) |  |  |

#### **III.B.22.** <a id="Secondary_Administrative_Subdivision"></a>**Secondary Administrative Subdivision Enumeration**

| **Secondary Subdivision** | **Country Code** | **DXCC Entity** | **Number of secondary subdivisions** | **Award** | **Subdivision List** | **Award Sponsor** | <a id="Sponsor_Defined_Code_Format"></a>**Sponsor Defined Code Format** | **Examples** |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| <a id="U_S_Counties"></a>U.S. Counties | 6 | [Alaska](#Enumeration_for_Country_Code_6_Alaska) |  | [USA-CA](#XL_CQ_USA_CA_AWARDS_RULES) | [Alaskan Counties](#Enumeration_Secondary_Administrative_Subdivision_6) | [CQ Magazine](#XL_CQ_Amateur_Radio) | \<Two-letter state abbr.\><br><br>*COMMA*<br><br>\<county name\> | MA,Middlesex → Massachusetts state, Middlesex county |
|  | 110 | [Hawaii](#Enumeration_for_Country_Code_110_Hawaii) | 5 |  | [CountyHunter](#XL_County_Hunter_Counties)<br><br>[FIPS 6-4](#XL_FIPS_6_4) |  |  |  |
|  | 291 | [United States](#Enumeration_for_Country_Code_291_United_States) | 3068 |  |  |  |  |  |
| <a id="Russian_Districts"></a>Russian Districts | 15 | [Asiatic Russia](#Enumeration_for_Country_Code_15_Asiatic_Russia) | 2644<br><br>(+ 180 deleted) | [RDA](http://www.rdaward.org/indexeng.htm) | [RDA List](http://www.rdaward.org/rda_eng.txt) | [Tambov award group ("TAG")](http://www.rdaward.org/indexeng.htm) | \<Two-letter Oblast abbr.\><br><br>*DASH*<br><br>*\<*<!-- -->Two-digit district code\> | AB-01 → Aginsky Buryatsky Autonomous Okrug,Aginsky Area |
|  | 54 | [European Russia](#Enumeration_for_Country_Code_54_European_Russia) |  |  |  |  |  |  |
|  | 61 | [Franz Josef Land](#Enumeration_for_Country_Code_61_Franz_Josef_Land) |  |  |  |  |  |  |
|  | 126 | [Kaliningrad](#Enumeration_for_Country_Code_126_Kaliningrad) |  |  |  |  |  |  |
|  | 151 | [Malyj Vysotski Is](#Enumeration_for_Country_Code_151_Malyj_Visotskij) |  |  |  |  |  |  |
| <a id="Ukrainian_Districts"></a>Ukrainian Districts | 288 | [Ukraine](#Enumeration_for_Country_Code_288_Ukraine) | 761 | URDA | [URDA List](#XL_UARL_URDA_LIST) | [UARL](#XL_UARL) | \<Two-letter Oblast abbr.\><br><br>*DASH*<br><br>*\<*<!-- -->Two-digit district code\> | CH-01 → Cherkasy Oblast, Prydniprovs'kyi district |
| <a id="Japanese_Cities"></a>Japanese Cities | 339 | [Japan](#Enumeration_for_Country_Code_339_Japan) | 815<br><br>(+ 99 deleted)<br> | [JCC](https://www.jarl.org/English/4_Library/A-4-2_Awards/Aw_jcc.htm) | [JCC List](https://www.jarl.org/English/4_Library/A-4-5_jcc-jcg/jcc-list.txt) | [JARL](https://www.jarl.org/English/0-2.htm) | \<Two-digit prefecture code\><br><br>\<Two-digit or four-digit city code\> | 0101→ Hokkaido Prefecture, City of Sapporo<br><br>100101→ Chiyoda Ku in Tokyo |
| <a id="Japanese_Ku"></a>Japanese Ku |  |  | 175<br><br>(+ 7 deleted) | [WAKU](https://www.jarl.org/English/4_Library/A-4-2_Awards/Aw_waku.htm) | [Ku List](https://www.jarl.org/English/4_Library/A-4-5_jcc-jcg/KU_Data-eng.xls) | [JARL](https://www.jarl.org/English/0-2.htm) | \<Two-digit prefecture code\><br><br>\<Two-digit city code\><br><br>\<Two-digit Ku code\> | 010101→ Hokkaido Prefecture, City of Sapporo, Chuo Ku |
| <a id="Japanese_Guns"></a>Japanese Guns |  |  | 379<br><br>(+ 244 deleted) | [JCG](https://www.jarl.org/English/4_Library/A-4-2_Awards/Aw_jcg.htm) | [JCG List](https://www.jarl.org/English/4_Library/A-4-5_jcc-jcg/jcg-list.txt) | [JARL](https://www.jarl.org/English/0-2.htm) | \<Two-digit prefecture code\><br><br>\<Three-digit gun code\> | 01001 → Hokkaido Prefecture, Akan Gun |
| <a id="Japanese_All"></a>Japanese Cities / Ku / Guns |  |  | See [Japanese Cities](#Japanese_Cities), [Japanese Ku](#Japanese_Ku), \& [Japanese Guns](#Japanese_Guns) | [AJA](https://www.jarl.org/English/4_Library/A-4-2_Awards/Aw_aja.htm) | [JCC List](https://www.jarl.org/English/4_Library/A-4-5_jcc-jcg/jcc-list.txt)<br><br>[Ku List](https://www.jarl.org/English/4_Library/A-4-5_jcc-jcg/KU_Data-eng.xls)<br><br>[JCG List](https://www.jarl.org/English/4_Library/A-4-5_jcc-jcg/jcg-list.txt) | [JARL](https://www.jarl.org/English/0-2.htm) | See [Japanese Cities](#Japanese_Cities), [Japanese Ku](#Japanese_Ku), \& [Japanese Guns](#Japanese_Guns) | See [Japanese Cities](#Japanese_Cities), [Japanese Ku](#Japanese_Ku), \& [Japanese Guns](#Japanese_Guns) |
| <a id="NZ_Counties"></a>NZ Counties | 170 | [New Zealand](#Enumeration_for_Country_Code_170_New_Zealand) | 112 | [NZ Counties](#XL_NZART) | NZART Lists<br><br>[North Island](#XL_NZART_AWARDS_COUNTIES_NORTH_ISLAND_COUNTIES)<br><br>[South Island](#XL_NZART_AWARDS_COUNTIES_SOUTH_ISLAND_COUNTIES) | [NZART](#XL_NZART) | \<Three-digit county code\> | 001→ Mangonui county |
| Spanish DMEs | 21 | Balearic Is. | 67 | [DME](#XL_URE_AWARDS) | [DME List](#XL_URE_DME_LIST) | [URE](#XL_URE) | \<Two-digit province code\><br><br>\<Three-digit city code\> | 33024 → Asturias province, Gijón city |
|  | 29 | Canary Is. | 88 |  |  |  |  |  |
|  | 32 | Ceuta \& Melilla | 2 |  |  |  |  |  |
|  | 281 | Spain | 7967 |  |  |  |  |  |

##### **III.B.22.a. U.S. Counties (Alaska) Enumeration**

| **Enumeration for U.S. Counties DXCC Entity Code 6 (Alaska)** |  |  |  |
| :---: | --- | --- | --- |
| **Code** | **Secondary Administrative Subdivision** | **Alaska Judicial District** | **Deleted** |
| AK,Aleutians East | Aleutians East | Alaska Third Judicial District |  |
| AK,Aleutians Islands | Aleutians Islands | Alaska Third Judicial District | Deleted |
| AK,Aleutians West | Aleutians West | Alaska Third Judicial District |  |
| AK,Anchorage | Anchorage | Alaska Third Judicial District |  |
| AK,Angoon | Angoon | Alaska First Judicial District | Deleted |
| AK,Barrow | Barrow | Alaska Second Judicial District | Deleted |
| AK,Bethel | Bethel | Alaska Fourth Judicial District |  |
| AK,Bristol Bay | Bristol Bay | Alaska Third Judicial District |  |
| AK,Cordova-McCarthy | Cordova-McCarthy | Alaska Third Judicial District | Deleted |
| AK,Denali | Denali | Alaska Fourth Judicial District |  |
| AK,Dillingham | Dillingham | Alaska Third Judicial District |  |
| AK,Fairbanks | Fairbanks | Alaska Fourth Judicial District |  |
| AK,Fairbanks North Star | Fairbanks North Star | Alaska Fourth Judicial District |  |
| AK,First Judicial District | First Judicial District | Alaska First Judicial District | Deleted |
| AK,Fourth Judicial District | Fourth Judicial District | Alaska Fourth Judicial District | Deleted |
| AK,Haines | Haines | Alaska First Judicial District |  |
| AK,Juneau | Juneau | Alaska First Judicial District |  |
| AK,Hoonah-Angoon | Hoonah-Angoon | Alaska First Judicial District |  |
| AK,Kenai Peninsula | Kenai Peninsula | Alaska Third Judicial District |  |
| AK,Kenai-Cook Inlet | Kenai-Cook Inlet | Alaska Third Judicial District | Deleted |
| AK,Ketchikan | Ketchikan | Alaska First Judicial District | Deleted |
| AK,Ketchikan Gateway | Ketchikan Gateway | Alaska First Judicial District |  |
| AK,Kobuk | Kobuk | Alaska Second Judicial District | Deleted |
| AK,Kodiak Island | Kodiak Island | Alaska Third Judicial District |  |
| AK,Kuskokwim | Kuskokwim | Alaska Fourth Judicial District | Deleted |
| AK,Kusilvak | Kusilvak | Alaska Second Judicial District |  |
| AK,Lake and Peninsula | Lake and Peninsula | Alaska Third Judicial District |  |
| AK,Lynn Canal-Icy Straits | Lynn Canal-Icy Straits | Alaska First Judicial District | Deleted |
| AK,Matanuska-Susitna | Matanuska-Susitna | Alaska Third Judicial District |  |
| AK,Nome | Nome | Alaska Second Judicial District |  |
| AK,North Slope | North Slope | Alaska Second Judicial District |  |
| AK,Northwest Arctic | Northwest Arctic | Alaska Second Judicial District |  |
| AK,Outer Ketchikan | Outer Ketchikan | Alaska First Judicial District | Deleted |
| AK,Palmer-Wasilla-Talkeetna | Palmer-Wasilla-Talkeetna | Alaska Third Judicial District | Deleted |
| AK,Petersburg | Petersburg | Alaska First Judicial District |  |
| AK,Pribilof Islands | Pribilof Islands | Alaska Third Judicial District |  |
| AK,Prince of Wales | Prince of Wales | Alaska First Judicial District | Deleted |
| AK,Prince of Wales-Hyder | Prince of Wales-Hyder | Alaska First Judicial District |  |
| AK,Prince of Wales-Outer Ketchikan | Prince of Wales-Outer Ketchikan | Alaska First Judicial District | Deleted |
| AK,Saint Matthew Island | Saint Matthew Island | Alaska Fourth Judicial District |  |
| AK,Second Judicial District | Second Judicial District | Alaska Second Judicial District | Deleted |
| AK,Seward | Seward | Alaska Third Judicial District | Deleted |
| AK,Sitka | Sitka | Alaska First Judicial District |  |
| AK,Skagway-Hoonah-Angoon | Skagway-Hoonah-Angoon | Alaska First Judicial District | Deleted |
| AK,Skagway | Skagway | Alaska First Judicial District |  |
| AK,Skagway-Yakuta | Skagway-Yakutat | Alaska First Judicial District | Deleted |
| AK,Skagway-Yakutat-Angoon | Skagway-Yakutat-Angoon | Alaska First Judicial District | Deleted |
| AK,Southeast Fairbanks | Southeast Fairbanks | Alaska Fourth Judicial District |  |
| AK,Third Judicial District | Third Judicial District | Alaska Second Judicial District | Deleted |
| AK,Upper Yukon | Upper Yukon | Alaska Fourth Judicial District | Deleted |
| AK,Valdez-Chitina-Whittier | Valdez-Chitina-Whittier | Alaska Third Judicial District | Deleted |
| AK,Valdez-Cordova | Valdez-Cordova | Alaska Third Judicial District |  |
| AK,Wade Hampton | Wade Hampton | Alaska Second Judicial District | Deleted |
| AK,Wales-Hyder | Wales-Hyder | Alaska First Judicial District |  |
| AK,Wrangell | Wrangell | Alaska First Judicial District |  |
| AK,Wrangell-Petersburg | Wrangell-Petersburg | Alaska First Judicial District | Deleted |
| AK,Yakutat | Yakutat | Alaska First Judicial District |  |
| AK,Yukon-Koyukuk | Yukon-Koyukuk | Alaska Fourth Judicial District |  |

#### **III.B.23.** <a id="Secondary_Administrative_Subdivision_Alt"></a>**Secondary Administrative Subdivision Alt Enumeration**

| **Secondary Subdivision** | **Country Code** | **DXCC Entity** | **Award** | **Subdivision Enumeration** | **Award Sponsor** |  | **Examples** |
| :--- | :--- | :--- | :--- | :--- | :--- | --- | :--- |
| <a id="NZ_Regions"></a>NZ\_Regions | [New Zealand](#Enumeration_for_Country_Code_170_New_Zealand) | 170 | [NZ Regions](#XL_NZART_AWARDS) | [NZ\_Regions](#NZ_Regions_Enumeration) | [NZART](#XL_NZART) | \<Enumeration\>:\<Region\>/\<District\> | NZ\_Regions:Hawkes Bay/Wairoa<br>→<br>Hawkes Bay region, Wairoa district |

##### **III.B.23.a.** <a id="NZ_Regions_Enumeration"></a>**NZ Regions Enumeration**

| **Code** | **Region** | **District** |
| :---: | :---: | :---: |
| NZ\_Regions:Northland/Far North | Northland | Far North |
| NZ\_Regions:Northland/Whangarei | Northland | Whangarei |
| NZ\_Regions:Northland/Kaipara | Northland | Kaipara |
| NZ\_Regions:Auckland/Rodney | Auckland | Rodney |
| NZ\_Regions:Auckland/North Shore | Auckland | North Shore |
| NZ\_Regions:Auckland/Waitakere | Auckland | Waitakere |
| NZ\_Regions:Auckland/Auckland | Auckland | Auckland |
| NZ\_Regions:Auckland/Manukau | Auckland | Manukau |
| NZ\_Regions:Auckland/Papakura | Auckland | Papakura |
| NZ\_Regions:Auckland/Franklin | Auckland | Franklin |
| NZ\_Regions:Waikato/Thames-Coromandel | Waikato | Thames-Coromandel |
| NZ\_Regions:Waikato/Hauraki | Waikato | Hauraki |
| NZ\_Regions:Waikato/Waikato | Waikato | Waikato |
| NZ\_Regions:Waikato/Matamata Piako | Waikato | Matamata Piako |
| NZ\_Regions:Waikato/Hamilton | Waikato | Hamilton |
| NZ\_Regions:Waikato/Waipa | Waikato | Waipa |
| NZ\_Regions:Waikato/Otorohanga | Waikato | Otorohanga |
| NZ\_Regions:Waikato/South Waikato | Waikato | South Waikato |
| NZ\_Regions:Waikato/Waitomo | Waikato | Waitomo |
| NZ\_Regions:Waikato/Taupo | Waikato | Taupo |
| NZ\_Regions:Bay of Plenty/Western Bay of Plenty | Bay of Plenty | Western Bay of Plenty |
| NZ\_Regions:Bay of Plenty/Tauranga | Bay of Plenty | Tauranga |
| NZ\_Regions:Bay of Plenty/Rotorua | Bay of Plenty | Rotorua |
| NZ\_Regions:Bay of Plenty/Kawerau | Bay of Plenty | Kawerau |
| NZ\_Regions:Bay of Plenty/Whakatane | Bay of Plenty | Whakatane |
| NZ\_Regions:Bay of Plenty/Opotiki | Bay of Plenty | Opotiki |
| NZ\_Regions:Gisborne/Gisborne | Gisborne | Gisborne |
| NZ\_Regions:Hawkes Bay/Wairoa | Hawkes Bay | Wairoa |
| NZ\_Regions:Hawkes Bay/Hastings | Hawkes Bay | Hastings |
| NZ\_Regions:Hawkes Bay/Napier | Hawkes Bay | Napier |
| NZ\_Regions:Hawkes Bay/Central Hawkes Bay | Hawkes Bay | Central Hawkes Bay |
| NZ\_Regions:Taranaki/New Plymouth | Taranaki | New Plymouth |
| NZ\_Regions:Taranaki/Stratford | Taranaki | Stratford |
| NZ\_Regions:Taranaki/South Taranaki | Taranaki | South Taranaki |
| NZ\_Regions:Wanganui-Manawatu/Ruapehu | Wanganui-Manawatu | Ruapehu |
| NZ\_Regions:Wanganui-Manawatu/Wanganui | Wanganui-Manawatu | Wanganui |
| NZ\_Regions:Wanganui-Manawatu/Rangitikei | Wanganui-Manawatu | Rangitikei |
| NZ\_Regions:Wanganui-Manawatu/Manawatu | Wanganui-Manawatu | Manawatu |
| NZ\_Regions:Wanganui-Manawatu/Palmerston North | Wanganui-Manawatu | Palmerston North |
| NZ\_Regions:Wanganui-Manawatu/Horowhenua | Wanganui-Manawatu | Horowhenua |
| NZ\_Regions:Wanganui-Manawatu/Tararua | Wanganui-Manawatu | Tararua |
| NZ\_Regions:Wellington/Masterton | Wellington | Masterton |
| NZ\_Regions:Wellington/Carterton | Wellington | Carterton |
| NZ\_Regions:Wellington/South Wairarapa | Wellington | South Wairarapa |
| NZ\_Regions:Wellington/Kapiti Coast | Wellington | Kapiti Coast |
| NZ\_Regions:Wellington/Porirua | Wellington | Porirua |
| NZ\_Regions:Wellington/Upper Hutt | Wellington | Upper Hutt |
| NZ\_Regions:Wellington/Lower Hutt | Wellington | Lower Hutt |
| NZ\_Regions:Wellington/Wellington | Wellington | Wellington |
| NZ\_Regions:Nelson/Nelson | Nelson | Nelson |
| NZ\_Regions:Marlborough/Marlborough | Marlborough | Marlborough |
| NZ\_Regions:Tasman/Tasman | Tasman | Tasman |
| NZ\_Regions:West Coast/Buller | West Coast | Buller |
| NZ\_Regions:West Coast/Grey | West Coast | Grey |
| NZ\_Regions:West Coast/Westland | West Coast | Westland |
| NZ\_Regions:Canterbury/Kaikoura | Canterbury | Kaikoura |
| NZ\_Regions:Canterbury/Hurunui | Canterbury | Hurunui |
| NZ\_Regions:Canterbury/Selwyn | Canterbury | Selwyn |
| NZ\_Regions:Canterbury/Waimakariri | Canterbury | Waimakariri |
| NZ\_Regions:Canterbury/Christchurch | Canterbury | Christchurch |
| NZ\_Regions:Canterbury/Banks Peninsula | Canterbury | Banks Peninsula |
| NZ\_Regions:Canterbury/Ashburton | Canterbury | Ashburton |
| NZ\_Regions:Canterbury/Mackenzie | Canterbury | Mackenzie |
| NZ\_Regions:Canterbury/Timaru | Canterbury | Timaru |
| NZ\_Regions:Canterbury/Waimate | Canterbury | Waimate |
| NZ\_Regions:Otago/Waitaki | Otago | Waitaki |
| NZ\_Regions:Otago/Queenstown-Lakes | Otago | Queenstown-Lakes |
| NZ\_Regions:Otago/Central Otago | Otago | Central Otago |
| NZ\_Regions:Otago/Dunedin | Otago | Dunedin |
| NZ\_Regions:Otago/Clutha | Otago | Clutha |
| NZ\_Regions:Southland/Gore | Southland | Gore |
| NZ\_Regions:Southland/Southland | Southland | Southland |
| NZ\_Regions:Southland/Invercargill | Southland | Invercargill |

#### **III.B.24.** <a id="SponsoredAward_Enumeration"></a>**Sponsored Award Enumeration**

Members of this enumeration follow a *SPONSOR\_PROGRAM\_AWARD* format.\
\
The *PROGRAM\_AWARD* parts of the enumeration are delegated to the sponsoring organization for definition.  The first part (*SPONSOR\_*) is one of the following values:

| **Sponsor** | **Sponsoring Organization** |
| :--- | :--- |
| ADIF\_ | [ADIF Development Group](#XL_ADIF_Development_Group) |
| ARI\_ | [ARI - l'Associazione Radioamatori Italiani](#XL_ARI) |
| ARRL\_ | [ARRL - American Radio Relay League](#XL_ARRL) |
| CQ\_ | [CQ Magazine](#XL_CQ_Amateur_Radio) |
| DARC\_ | [DARC - Deutscher Amateur-Radio-Club e.V.](#XL_DARC) |
| EQSL\_ | [eQSL](#XL_EQSL) |
| IARU\_ | [IARU - International Amateur Radio Union](#XL_IARU) |
| JARL\_ | [JARL - Japan Amateur Radio League](#XL_JARL) |
| RSGB\_ | [RSGB - Radio Society of Great Britain](#XL_RSGB) |
| TAG\_ | [TAG - Tambov award group](#XL_TAG) |
| WABAG\_ | [WAB - Worked all Britain](#XL_WAB) |

(Note: ADIF\_ is used in examples in this specification and in test QSO records only.)

### 

#### **III.B.25.** <a id="Submode_Enumeration"></a>**Submode Enumeration**

| **Submode** | **Mode** | **Description** |
| :--- | :--- | :--- |
| 8PSK125 | PSK |  |
| 8PSK125F | PSK |  |
| 8PSK125FL | PSK |  |
| 8PSK250 | PSK |  |
| 8PSK250F | PSK |  |
| 8PSK250FL | PSK |  |
| 8PSK500 | PSK |  |
| 8PSK500F | PSK |  |
| 8PSK1000 | PSK |  |
| 8PSK1000F | PSK |  |
| 8PSK1200F | PSK |  |
| AMTORFEC | TOR |  |
| ASCI | RTTY |  |
| C4FM | DIGITALVOICE | C4FM 4-level FSK<br><br>*See the Propagation\_Mode enumeration section for* [*examples of representing C4FM voice transmissions*](#Propagation_Mode_Enumeration_VHF_Voice_Examples)*.* |
| CHIP64 | CHIP |  |
| CHIP128 | CHIP |  |
| DMR | DIGITALVOICE | Digital Mobile Radio<br><br>*See the Propagation\_Mode enumeration section for* [*examples of representing DMR voice transmissions*](#Propagation_Mode_Enumeration_VHF_Voice_Examples)*.* |
| DOM-M | DOMINO |  |
| DOM4 | DOMINO |  |
| DOM5 | DOMINO |  |
| DOM8 | DOMINO |  |
| DOM11 | DOMINO |  |
| DOM16 | DOMINO |  |
| DOM22 | DOMINO |  |
| DOM44 | DOMINO |  |
| DOM88 | DOMINO |  |
| DOMINOEX | DOMINO |  |
| DOMINOF | DOMINO |  |
| DSTAR | DIGITALVOICE | Digital Smart Technologies for Amateur Radio<br><br>*See the Propagation\_Mode enumeration section for* [*examples of representing DSTAR voice transmissions*](#Propagation_Mode_Enumeration_VHF_Voice_Examples)*.* |
| FMHELL | HELL |  |
| FREEDATA | DYNAMIC | [Data communications leveraging Codec2 HF modems](#XL_FREEDATA) |
| FREEDV | DIGITALVOICE | [Digital voice mode for HF radio implemented with open source](#XL_FREEDV) |
| FSK31 | PSK |  |
| FSKH105 | HELL |  |
| FSKH245 | HELL |  |
| FSKHELL | HELL |  |
| FSQCALL | MFSK | [FSQCall protocol](#XL_FSQCall_Protocol) used with FSQ (Fast Simple QSO) transmission mode |
| FST4 | MFSK | This is a digital mode supported by the [WSJT-X software](#XL_WSJT_X) |
| FST4W | MFSK | This is a digital mode supported by the [WSJT-X software](#XL_WSJT_X) that is for quasi-beacon transmissions of WSPR-style messages |
| FT2 | MFSK |  |
| FT4 | MFSK | [FT4](#XL_FT4_Protocol) is a digital mode designed specifically for radio contesting |
| GTOR | TOR |  |
| HELL80 | HELL |  |
| HELLX5 | HELL |  |
| HELLX9 | HELL |  |
| HFSK | HELL |  |
| ISCAT-A | ISCAT |  |
| ISCAT-B | ISCAT |  |
| JS8 | MFSK | [Jordan Sherer designed 8-FSK modulation](#XL_JS8Call_Description) |
| JT4A | JT4 |  |
| JT4B | JT4 |  |
| JT4C | JT4 |  |
| JT4D | JT4 |  |
| JT4E | JT4 |  |
| JT4F | JT4 |  |
| JT4G | JT4 |  |
| JT9-1 | JT9 |  |
| JT9-2 | JT9 |  |
| JT9-5 | JT9 |  |
| JT9-10 | JT9 |  |
| JT9-30 | JT9 |  |
| JT9A | JT9 |  |
| JT9B | JT9 |  |
| JT9C | JT9 |  |
| JT9D | JT9 |  |
| JT9E | JT9 |  |
| JT9E FAST | JT9 |  |
| JT9F | JT9 |  |
| JT9F FAST | JT9 |  |
| JT9G | JT9 |  |
| JT9G FAST | JT9 |  |
| JT9H | JT9 |  |
| JT9H FAST | JT9 |  |
| JT65A | JT65 |  |
| JT65B | JT65 |  |
| JT65B2 | JT65 |  |
| JT65C | JT65 |  |
| JT65C2 | JT65 |  |
| JTMS | MFSK |  |
| JTTY | MFSK |  |
| LSB | SSB | Amplitude modulated voice telephony, lower-sideband, suppressed-carrier |
| M17 | DIGITALVOICE | [Digital radio protocol using the Codec 2 voice encoder](#XL_M17) |
| MFSK4 | MFSK |  |
| MFSK8 | MFSK |  |
| MFSK11 | MFSK |  |
| MFSK16 | MFSK |  |
| MFSK22 | MFSK |  |
| MFSK31 | MFSK |  |
| MFSK32 | MFSK |  |
| MFSK64 | MFSK |  |
| MFSK64L | MFSK |  |
| MFSK128 | MFSK |  |
| MFSK128L | MFSK |  |
| NAVTEX | TOR |  |
| OLIVIA 4/125 | OLIVIA |  |
| OLIVIA 4/250 | OLIVIA |  |
| OLIVIA 8/250 | OLIVIA |  |
| OLIVIA 8/500 | OLIVIA |  |
| OLIVIA 16/500 | OLIVIA |  |
| OLIVIA 16/1000 | OLIVIA |  |
| OLIVIA 32/1000 | OLIVIA |  |
| OPERA-BEACON | OPERA |  |
| OPERA-QSO | OPERA |  |
| PAC2 | PAC |  |
| PAC3 | PAC |  |
| PAC4 | PAC |  |
| PAX2 | PAX |  |
| PCW | CW | Coherent CW |
| PSK10 | PSK |  |
| PSK31 | PSK |  |
| PSK63 | PSK |  |
| PSK63F | PSK |  |
| PSK63RC10 | PSK |  |
| PSK63RC20 | PSK |  |
| PSK63RC32 | PSK |  |
| PSK63RC4 | PSK |  |
| PSK63RC5 | PSK |  |
| PSK125 | PSK |  |
| PSK125RC10 | PSK |  |
| PSK125RC12 | PSK |  |
| PSK125RC16 | PSK |  |
| PSK125RC4 | PSK |  |
| PSK125RC5 | PSK |  |
| PSK250 | PSK |  |
| PSK250RC2 | PSK |  |
| PSK250RC3 | PSK |  |
| PSK250RC5 | PSK |  |
| PSK250RC6 | PSK |  |
| PSK250RC7 | PSK |  |
| PSK500 | PSK |  |
| PSK500RC2 | PSK |  |
| PSK500RC3 | PSK |  |
| PSK500RC4 | PSK |  |
| PSK800RC2 | PSK |  |
| PSK1000 | PSK |  |
| PSK1000RC2 | PSK |  |
| PSKAM10 | PSK |  |
| PSKAM31 | PSK |  |
| PSKAM50 | PSK |  |
| PSKFEC31 | PSK |  |
| PSKHELL | HELL |  |
| QPSK31 | PSK |  |
| Q65 | MFSK |  |
| QPSK63 | PSK |  |
| QPSK125 | PSK |  |
| QPSK250 | PSK |  |
| QPSK500 | PSK |  |
| QRA64A | QRA64 |  |
| QRA64B | QRA64 |  |
| QRA64C | QRA64 |  |
| QRA64D | QRA64 |  |
| QRA64E | QRA64 |  |
| RIBBIT\_PIX | OFDM | Images transmitted using [Ribbit](#XL_RIBBIT) |
| RIBBIT\_SMS | OFDM | Short text messages transmitted using [Ribbit](#XL_RIBBIT) |
| ROS-EME | ROS |  |
| ROS-HF | ROS |  |
| ROS-MF | ROS |  |
| SCAMP\_FAST | FSK | [SCAMP](#XL_RFBITBANGER_SCAMP) fast FSK |
| SCAMP\_OO | MTONE | [SCAMP](#XL_RFBITBANGER_SCAMP) single modulated tone on/off keying |
| SCAMP\_OO\_SLW | MTONE | [SCAMP](#XL_RFBITBANGER_SCAMP) single modulated tone on/off slow keying |
| SCAMP\_SLOW | FSK | [SCAMP](#XL_RFBITBANGER_SCAMP) slow FSK |
| SCAMP\_VSLOW | FSK | [SCAMP](#XL_RFBITBANGER_SCAMP) very slow FSK |
| SIM31 | PSK |  |
| SITORB | TOR |  |
| SLOWHELL | HELL |  |
| THOR-M | THOR |  |
| THOR4 | THOR |  |
| THOR5 | THOR |  |
| THOR8 | THOR |  |
| THOR11 | THOR |  |
| THOR16 | THOR |  |
| THOR22 | THOR |  |
| THOR25X4 | THOR |  |
| THOR50X1 | THOR |  |
| THOR50X2 | THOR |  |
| THOR100 | THOR |  |
| THRBX | THRB |  |
| THRBX1 | THRB |  |
| THRBX2 | THRB |  |
| THRBX4 | THRB |  |
| THROB1 | THRB |  |
| THROB2 | THRB |  |
| THROB4 | THRB |  |
| USB | SSB | Amplitude modulated voice telephony, upper-sideband, suppressed-carrier |
| VARA HF | DYNAMIC | Channel adaptive high-speed modem for HF |
| VARA SATELLITE | DYNAMIC | Channel adaptive high-speed modem for satellite operations |
| VARA FM 1200 | DYNAMIC | Channel adaptive high-speed modem for FM transceivers |
| VARA FM 9600 | DYNAMIC | Channel adaptive high-speed modem for FM transceivers |

---

### **III.C. Fields**

### **III.C.1. ADIF-defined Fields**

ADIF Field Names are case-insensitive.

III.C.1.a Header Fields

In the header, no field name may appear in more than one Data Specifier.

| **Field Name** | **Data Type** | **Enumeration** | **Description** |
| :--- | :--- | :--- | :--- |
| ADIF\_VER | [String](#String) |  | Identifies the version of ADIF used in this file in the format X.Y.Z where<br>● X is an integer designating the ADIF epoch.<br>● Y is an integer between 0 and 9 designating the major version.<br>● Z is an integer between 0 and 9 designating the minor version. |
| CREATED\_TIMESTAMP | [String](#String) |  | Identifies the UTC date and time that the file was created in the format of 15 characters YYYYMMDD HHMMSS where<br>YYYYMMDD is a [Date](#Date) data type.<br>HHMMSS is a 6 character [Time](#Time) data type. |
| PROGRAMID | [String](#String) |  | Identifies the name of the logger, converter, or utility that created or processed this ADIF content.<br><br>To help avoid name clashes, the [ADIF PROGRAMID Register](https://adif.org.uk/programids.html) provides a voluntary list of PROGRAMID values. |
| PROGRAMVERSION | [String](#String) |  | Identifies the version of the logger, converter, or utility that created or processed this ADIF file. |
| <a id="USERDEF"></a>USERDEF*n* | [String](#String) |  | Specifies the name and optional enumeration or range of the *n*th user-defined field, where *n* is a positive integer.<br><br>The name of a user-defined field may **not**<br>● be an ADIF Field name.<br>● contain<br>○ a comma.<br>○ a colon.<br>○ an open-angle-bracket or close-angle-bracket character.<br>○ an open-curly-bracket or close-curly-bracket character.<br>● begin or end with a space character. |

III.C.1.b <a id="QSO_Fields"></a>QSO Fields

A Field can specify a <a id="default_value"></a> Default Value to be assumed when that Field is not specified in a QSO record, or when a Data-Specifier for that Field contains no data.

In a record, no field name may appear in more than one Data Specifier.

| **Field Name** | **Data Type** | **Enumeration** | **Description** |
| :--- | :--- | :--- | :--- |
| ADDRESS | [MultilineString](#MultilineString) |  | the [contacted station's](#QSO_Field_CALL) complete mailing address: full name, street address, city, postal code, and country |
| ADDRESS\_INTL | [IntlMultilineString](#IntlMultilineString) |  | the [contacted station's](#QSO_Field_CALL) complete mailing address: full name, street address, city, postal code, and country |
| AGE | [Number](#Number) |  | the [contacted station's](#QSO_Field_CALL) operator's age in years in the range 0 to 120 (inclusive) |
| ALTITUDE | [Number](#Number) |  | the height of the [contacted station](#QSO_Field_CALL) in meters relative to Mean Sea Level (MSL).<br><br>For example 1.5 km is `<ALTITUDE:4>1500` and 10.5 m is `<ALTITUDE:4>10.5` |
| ANT\_AZ | [Number](#Number) |  | the [logging station's](#QSO_Field_STATION_CALLSIGN) antenna azimuth, in degrees with a value between 0 to 360 (inclusive).  Values outside this range are [import-only](#Deprecation) and must be normalized for export (e.g. 370 is exported as 10).<br>True north is 0 degrees with values increasing in a clockwise direction. |
| ANT\_EL | [Number](#Number) |  | the [logging station's](#QSO_Field_STATION_CALLSIGN) antenna elevation, in degrees with a value between -90 to 90 (inclusive).  Values outside this range are [import-only](#Deprecation) and must be normalized for export (e.g. 100 is exported as 80).<br>The horizon is 0 degrees with values increasing as the angle moves in an upward direction. |
| ANT\_PATH | [Enumeration](#Enumeration) | [Ant Path](#ANT_PATH_Enumeration) | the signal path |
| ARRL\_SECT | [Enumeration](#Enumeration) | [ARRL Section](#ARRL_Section_Enumeration) | the [contacted station's](#QSO_Field_CALL) [ARRL section](#XL_ARRL_Section_Abbreviations) |
| AWARD\_SUBMITTED | [SponsoredAwardList](#SponsoredAwardList) | [Sponsored Award](#SponsoredAward_Enumeration) | the list of awards submitted to a sponsor.<br><br>note that this field might not be used in a QSO record.  It might be used to convey information about a user's "Award Account" between an award sponsor and the user.  For example, AA6YQ might submit a request for awards by sending the following:<br><br>`<CALL:5>AA6YQ <AWARD_SUBMITTED:64>ADIF_CENTURY_BASIC,ADIF_CENTURY_SILVER, ADIF_SPECTRUM_100-160m` |
| AWARD\_GRANTED | [SponsoredAwardList](#SponsoredAwardList) | [Sponsored Award](#SponsoredAward_Enumeration) | the list of awards granted by a sponsor.<br><br>note that this field might not be used in a QSO record.  It might be used to convey information about a user's "Award Account" between an award sponsor and the user.  For example, in response to a request "send me a list of the awards granted to AA6YQ", this might be received:<br><br>`<CALL:5>AA6YQ <AWARD_GRANTED:64>ADIF_CENTURY_BASIC,ADIF_CENTURY_SILVER, ADIF_SPECTRUM_100-160m` |
| A\_INDEX | [Number](#Number) |  | the geomagnetic A index at the time of the QSO in the range 0 to 400 (inclusive) |
| BAND | [Enumeration](#Enumeration) | [Band](#Band_Enumeration) | QSO Band |
| BAND\_RX | [Enumeration](#Enumeration) | [Band](#Band_Enumeration) | in a split frequency QSO, the [logging station's](#QSO_Field_STATION_CALLSIGN) receiving band |
| CALL | [String](#String) |  | the contacted station's callsign |
| CHECK | [String](#String) |  | contest check (e.g. for ARRL Sweepstakes) |
| CLASS | [String](#String) |  | contest class (e.g. for ARRL Field Day) |
| CLUBLOG\_QSO\_UPLOAD\_DATE | [Date](#Date) |  | the date the QSO was last uploaded to the [Club Log](#XL_CLUB_LOG) online service |
| CLUBLOG\_QSO\_UPLOAD\_STATUS | [Enumeration](#Enumeration) | [QSO Upload Status](#QSOUploadStatus_Enumeration) | the upload status of the QSO on the [Club Log](#XL_CLUB_LOG) online service |
| CNTY | [Enumeration](#Enumeration) | ([Secondary Administrative Subdivision](#Secondary_Administrative_Subdivision), function of [DXCC](#QSO_Field_DXCC) field's value) | the [contacted station's](#QSO_Field_CALL) Secondary Administrative Subdivision (e.g. US county, JA Gun), in the [specified format](#Sponsor_Defined_Code_Format) |
| CNTY\_ALT | [Secondary<br>Administrative<br>SubdivisionListAlt](#SecondaryAdministrativeSubdivisionListAlt) |  | a semicolon (;) delimited, unordered list of Secondary Administrative Subdivision Alt codes for the [contacted station](#QSO_Field_CALL)<br><br>See the [Data Type](#SecondaryAdministrativeSubdivisionListAlt) for details. |
| COMMENT | [String](#String) |  | comment field for QSO<br><br>for a message to be incorporated in a paper or electronic QSL for the [contacted station's operator](#QSO_Field_CALL), use the [QSLMSG](#QSO_Field_QSLMSG) field<br><br>recommended use: information of interest to the [contacted station's operator](#QSO_Field_CALL) |
| COMMENT\_INTL | [IntlString](#IntlString) |  | comment field for QSO<br><br>for a message to be incorporated in a paper or electronic QSL for the [contacted station's operator](#QSO_Field_CALL), use the [QSLMSG\_INTL](#QSO_Field_QSLMSG_INTL) field<br><br>recommended use: information of interest to the [contacted station's operator](#QSO_Field_CALL) |
| CONT | [Enumeration](#Enumeration) | [Continent](#Continent_Enumeration) | the [contacted station's](#QSO_Field_CALL) Continent |
| CONTACTED\_OP | [String](#String) |  | the callsign of the individual operating the [contacted station](#QSO_Field_CALL) |
| CONTEST\_ID | [String](#String) | [Contest ID](#Contest_ID) | QSO Contest Identifier<br>use enumeration values for interoperability |
| COUNTRY | [String](#String) |  | the [contacted station's](#QSO_Field_CALL) DXCC entity name |
| COUNTRY\_INTL | [IntlString](#IntlString) |  | the [contacted station's](#QSO_Field_CALL) DXCC entity name |
| CQZ | [PositiveInteger](#PositiveInteger) |  | the [contacted station's](#QSO_Field_CALL) [CQ Zone](#XL_CQ_Amateur_Radio) in the range 1 to 40 (inclusive) |
| CREDIT\_SUBMITTED | [CreditList](#CreditList)<br><br>[AwardList](#AwardList)  ([import-only](#Deprecation)) | [Credit](#Credit_Enumeration)<br><br>[Award](#Award_Enumeration)  ([import-only](#Deprecation)) | the list of credits sought for this QSO<br><br>Use of data type [AwardList](#AwardList) and enumeration [Award](#Award_Enumeration) are [import-only](#Deprecation) |
| CREDIT\_GRANTED | [CreditList](#CreditList)<br><br>[AwardList](#AwardList)  ([import-only](#Deprecation)) | [Credit](#Credit_Enumeration)<br><br>[Award](#Award_Enumeration)  ([import-only](#Deprecation)) | the list of credits granted to this QSO<br><br>Use of data type [AwardList](#AwardList) and enumeration [Award](#Award_Enumeration) are [import-only](#Deprecation) |
| DARC\_DOK | [Enumeration](#Enumeration) | (DOKs and Special DOKs listed on the [DARC website](#XL_DARC)) | the [contacted station's](#QSO_Field_CALL) DARC DOK (District Location Code)<br><br>A DOK comprises letters and numbers, e.g. `<DARC_DOK:3>A01`<br>Note that DARC provides two different lists - one for DOKs and one for Special DOKs. |
| DCL\_QSLRDATE | [Date](#Date) |  | date QSL received from [DCL](#XL_DARC_DCL)<br><br>(only valid if DCL\_QSL\_RCVD is Y, I, or V)<br>(V [import-only](#Deprecation)) |
| DCL\_QSLSDATE | [Date](#Date) |  | date QSL sent to [DCL](#XL_DARC_DCL)<br><br>(only valid if DCL\_QSL\_SENT is Y, Q, or I) |
| DCL\_QSL\_RCVD | [Enumeration](#Enumeration) | [QSL Rcvd](#QSLRcvd_Enumeration) | [DCL](#XL_DARC_DCL) QSL received status<br><br>[Default Value](#default_value): N |
| DCL\_QSL\_SENT | [Enumeration](#Enumeration) | [QSL Sent](#QSLSent_Enumeration) | [DCL](#XL_DARC_DCL) QSL sent status<br><br>[Default Value](#default_value): N |
| DISTANCE | [Number](#Number) |  | the distance between the [logging station](#QSO_Field_STATION_CALLSIGN) and the [contacted station](#QSO_Field_CALL) in kilometers via the specified [signal path](#QSO_Field_ANT_PATH) with a value greater than or equal to 0 |
| DXCC | [Enumeration](#Enumeration) | [DXCC Entity Code](#DXCC_Entity_Code_Enumeration) | the [contacted station's](#QSO_Field_CALL) [DXCC Entity Code](#DXCC_Entity_Code_Enumeration)<br><br>\<DXCC:1\>0 means that the contacted station is known not to be within a DXCC entity. |
| EMAIL | [String](#String) |  | the [contacted station's](#QSO_Field_CALL) email address |
| EQ\_CALL | [String](#String) |  | the [contacted station's](#QSO_Field_CALL) owner's callsign |
| EQSL\_AG | [Enumeration](#Enumeration) | [EQSL\_AG](#EQSL_AG_Enumeration) | indicates whether the QSO is known to be "[Authenticity Guaranteed](#XL_EQSL_CTOC_QSO_VERIFICATION)" by [eQSL](http://www.eqsl.cc/) <br><br>Default value: U |
| EQSL\_QSLRDATE | [Date](#Date) |  | date QSL received from [eQSL.cc](http://www.eqsl.cc/)<br>(only valid if EQSL\_QSL\_RCVD is Y, I, or V)<br>(V [import-only](#Deprecation)) |
| EQSL\_QSLSDATE | [Date](#Date) |  | date QSL sent to [eQSL.cc](http://www.eqsl.cc/)<br>(only valid if EQSL\_QSL\_SENT is Y, Q, or I) |
| EQSL\_QSL\_RCVD | [Enumeration](#Enumeration) | [QSL Rcvd](#QSLRcvd_Enumeration) | [eQSL.cc](http://www.eqsl.cc/) QSL received status<br><br>instead of V ([import-only](#Deprecation)) use<br>`<`[`CREDIT_GRANTED`](#QSO_Field_CREDIT_GRANTED)`:42>CQWAZ:eqsl,CQWAZ_BAND:eqsl,CQWAZ_MODE:eqsl`<br><br>[Default Value](#default_value): N |
| EQSL\_QSL\_SENT | [Enumeration](#Enumeration) | [QSL Sent](#QSLSent_Enumeration) | [eQSL.cc](http://www.eqsl.cc/) QSL sent status<br><br>[Default Value](#default_value): N |
| FISTS | [PositiveInteger](#PositiveInteger) |  | the [contacted station's](#QSO_Field_CALL) [FISTS CW Club](https://fists.co.uk/) member number with a value greater than 0. |
| FISTS\_CC | [PositiveInteger](#PositiveInteger) |  | the [contacted station's](#QSO_Field_CALL) [FISTS CW Club](https://fists.co.uk/) Century Certificate (CC) number with a value greater than 0. |
| FORCE\_INIT | [Boolean](#Boolean) |  | new EME "initial" |
| FREQ | [Number](#Number) |  | QSO frequency in Megahertz |
| FREQ\_RX | [Number](#Number) |  | in a split frequency QSO, the [logging station's](#QSO_Field_STATION_CALLSIGN) receiving frequency in Megahertz |
| GRIDSQUARE | [GridSquare](#GridSquare) |  | the [contacted station's](#QSO_Field_CALL) 2-character, 4-character, 6-character, or 8-character [Maidenhead Grid Square](#Maidenhead_Locator)<br><br>For 10 or 12 character locators, store the first 8 characters in GRIDSQUARE and the additional 2 or 4 characters in the [GRIDSQUARE\_EXT field](#QSO_Field_GRIDSQUARE_EXT) |
| GRIDSQUARE\_EXT | [GridSquareExt](#GridSquareExt) |  | for a [contacted station's](#QSO_Field_CALL) 10-character [Maidenhead locator](#Maidenhead_Locator), supplements the [GRIDSQUARE](#QSO_Field_GRIDSQUARE) field by containing characters 9 and 10.  For a contacted station's 12-character Maidenhead locator, supplements the [GRIDSQUARE](#QSO_Field_GRIDSQUARE) field by containing characters 9, 10, 11 and 12.<br>Characters 9 and 10 are case-insensitive ASCII letters in the range A-X.  Characters 11 and 12 are [Digits](#Digit) in the range 0 to 9.<br>On export, the field length must be 2 or 4.<br>On import, if the field length is greater than 4, the additional characters must be ignored.<br>Example of exporting the 10-character locator FN01MH42BQ:<br>`<GRIDSQUARE:8>FN01MH42 <GRIDSQUARE_EXT:2>BQ` |
| GUEST\_OP | [String](#String) |  | [import-only](#Deprecation): use [OPERATOR](#QSO_Field_OPERATOR) instead |
| HAMLOGEU\_QSO\_UPLOAD\_DATE | [Date](#Date) |  | the date the QSO was last uploaded to the [HAMLOG.EU](#XL_HAMLOG_EU) online service |
| HAMLOGEU\_QSO\_UPLOAD\_STATUS | [Enumeration](#Enumeration) | [QSO Upload Status](#QSOUploadStatus_Enumeration) | the upload status of the QSO on the [HAMLOG.EU](#XL_HAMLOG_EU) online service |
| HAMQTH\_QSO\_UPLOAD\_DATE | [Date](#Date) |  | the date the QSO was last uploaded to the [HamQTH.com](#XL_HAMQTH_COM_API) online service |
| HAMQTH\_QSO\_UPLOAD\_STATUS | [Enumeration](#Enumeration) | [QSO Upload Status](#QSOUploadStatus_Enumeration) | the upload status of the QSO on the [HamQTH.com](#XL_HAMQTH_COM_API) online service |
| HRDLOG\_QSO\_UPLOAD\_DATE | [Date](#Date) |  | the date the QSO was last uploaded to the [HRDLog.net](#XL_HRDLOG_NET) online service |
| HRDLOG\_QSO\_UPLOAD\_STATUS | [Enumeration](#Enumeration) | [QSO Upload Status](#QSOUploadStatus_Enumeration) | the upload status of the QSO on the [HRDLog.net](#XL_HRDLOG_NET) online service |
| IOTA | [IOTARefNo](#IOTARefNo) |  | the [contacted station's](#QSO_Field_CALL) [IOTA](#XL_RSGB_IOTA) designator, in format CC-XXX, where<br>CC is a member of the [Continent](#Continent_Enumeration) enumeration<br>XXX is the island group designator, where 1 \<= XXX \<= 999  \[use leading zeroes\] |
| IOTA\_ISLAND\_ID | [PositiveInteger](#PositiveInteger) |  | the [contacted station's](#QSO_Field_CALL) [IOTA](#XL_RSGB_IOTA) Island Identifier, an 8-digit integer in the range 1 to 99999999 \[leading zeroes optional\] |
| ITUZ | [PositiveInteger](#PositiveInteger) |  | the [contacted station's](#QSO_Field_CALL) [ITU zone](#XL_RSGB_ITU_ZONE_LIST) in the range 1 to 90 (inclusive) |
| K\_INDEX | [Integer](#Integer) |  | the geomagnetic K index at the time of the QSO in the range 0 to 9 (inclusive) |
| LAT | [Location](#Location) |  | the [contacted station's](#QSO_Field_CALL) latitude |
| LON | [Location](#Location) |  | the [contacted station's](#QSO_Field_CALL) longitude |
| LOTW\_QSLRDATE | [Date](#Date) |  | date QSL received from [ARRL Logbook of the World](http://www.arrl.org/lotw/)<br>(only valid if LOTW\_QSL\_RCVD is Y, I, or V)<br>(V [import-only](#Deprecation)) |
| LOTW\_QSLSDATE | [Date](#Date) |  | date QSL sent to [ARRL Logbook of the World](http://www.arrl.org/lotw/)<br>(only valid if LOTW\_QSL\_SENT is Y, Q, or I) |
| LOTW\_QSL\_RCVD | [Enumeration](#Enumeration) | [QSL Rcvd](#QSLRcvd_Enumeration) | [ARRL Logbook of the World](http://www.arrl.org/lotw/) QSL received status<br><br>instead of V ([import-only](#Deprecation)) use<br>`<`[`CREDIT_GRANTED`](#QSO_Field_CREDIT_GRANTED)`:39>DXCC:lotw,DXCC_BAND:lotw,DXCC_MODE:lotw`<br><br>[Default Value](#default_value): N |
| LOTW\_QSL\_SENT | [Enumeration](#Enumeration) | [QSL Sent](#QSLSent_Enumeration) | [ARRL Logbook of the World](http://www.arrl.org/lotw/) QSL sent status<br><br>[Default Value](#default_value): N |
| MAX\_BURSTS | [Number](#Number) |  | maximum length of meteor scatter bursts heard by the [logging station](#QSO_Field_STATION_CALLSIGN), in seconds with a value greater than or equal to 0 |
| <a id="MODE"></a>MODE | [Enumeration](#Enumeration) | [Mode](#Mode_Enumeration) | QSO Mode |
| MORSE\_KEY\_INFO | [String](#String) |  | details of the [contacted station's](#QSO_Field_CALL) Morse key (e.g. make, model, etc).<br><br>Example:<br>`<MORSE_KEY_INFO:16>Begali Sculpture` |
| MORSE\_KEY\_TYPE | [Enumeration](#Enumeration) | [Morse Key Type](#Morse_Key_Type_Enumeration) | the [contacted station's](#QSO_Field_CALL) Morse key type (e.g. straight key, bug, etc).<br><br>Example for a dual-lever paddle:<br>`<MORSE_KEY_TYPE:2>DP` |
| MS\_SHOWER | [String](#String) |  | For Meteor Scatter QSOs, the name of the meteor shower in progress |
| MY\_ALTITUDE | [Number](#Number) |  | the height of the [logging station](#QSO_Field_STATION_CALLSIGN) in meters relative to Mean Sea Level (MSL).<br><br>For example 1.5 km is `<MY_ALTITUDE:4>1500` and 10.5 m is `<MY_ALTITUDE:4>10.5` |
| MY\_ANTENNA | [String](#String) |  | the [logging station's](#QSO_Field_STATION_CALLSIGN) antenna |
| MY\_ANTENNA\_INTL | [IntlString](#IntlString) |  | the [logging station's](#QSO_Field_STATION_CALLSIGN) antenna |
| MY\_ARRL\_SECT | [Enumeration](#Enumeration) | [ARRL Section](#ARRL_Section_Enumeration) | the [logging station's](#QSO_Field_STATION_CALLSIGN) [ARRL section](#XL_ARRL_Section_Abbreviations) |
| MY\_CITY | [String](#String) |  | the [logging station's](#QSO_Field_STATION_CALLSIGN) city |
| MY\_CITY\_INTL | [IntlString](#IntlString) |  | the [logging station's](#QSO_Field_STATION_CALLSIGN) city |
| MY\_CNTY | [Enumeration](#Enumeration) | ([Secondary Administrative Subdivision](#Secondary_Administrative_Subdivision), function of [MY\_DXCC](#QSO_Field_MY_DXCC) field's value) | the [logging station's](#QSO_Field_STATION_CALLSIGN) Secondary Administrative Subdivision (e.g. US county, JA Gun), in the [specified format](#Sponsor_Defined_Code_Format) |
| MY\_CNTY\_ALT | [Secondary<br>Administrative<br>SubdivisionListAlt](#SecondaryAdministrativeSubdivisionListAlt) |  | a semicolon (;) delimited, unordered list of Secondary Administrative Subdivision Alt codes for the [logging station](#QSO_Field_STATION_CALLSIGN)<br><br>See the [Data Type](#SecondaryAdministrativeSubdivisionListAlt) for details. |
| <a id="MY_COUNTRY"></a>MY\_COUNTRY | [String](#String) | [Country](#DXCC_Entity_Code_Enumeration) | the [logging station's](#QSO_Field_STATION_CALLSIGN) DXCC entity name |
| MY\_COUNTRY\_INTL | [IntlString](#IntlString) | [Country](#DXCC_Entity_Code_Enumeration) | the [logging station's](#QSO_Field_STATION_CALLSIGN) DXCC entity name |
| MY\_CQ\_ZONE | [PositiveInteger](#PositiveInteger) |  | the [logging station's](#QSO_Field_STATION_CALLSIGN) [CQ Zone](#XL_CQ_Amateur_Radio) in the range 1 to 40 (inclusive) |
| MY\_DARC\_DOK | [Enumeration](#Enumeration) | (DOKs and Special DOKs listed on the [DARC website](#XL_DARC)) | the [logging station's](#QSO_Field_STATION_CALLSIGN) DARC DOK (District Location Code)<br><br>A DOK comprises letters and numbers, e.g. `<MY_DARC_DOK:3>A01`<br>Note that DARC provides two different lists - one for DOKs and one for Special DOKs. |
| MY\_DXCC | [Enumeration](#Enumeration) | [DXCC Entity Code](#DXCC_Entity_Code_Enumeration) | the [logging station's](#QSO_Field_STATION_CALLSIGN) [DXCC Entity Code](#DXCC_Entity_Code_Enumeration)<br><br>\<MY\_DXCC:1\>0 means that the [logging station](#QSO_Field_STATION_CALLSIGN) is known not to be within a DXCC entity. |
| MY\_FISTS | [PositiveInteger](#PositiveInteger) |  | the [logging station's](#QSO_Field_STATION_CALLSIGN) [FISTS CW Club](https://fists.co.uk/) member number with a value greater than 0. |
| MY\_GRIDSQUARE | [GridSquare](#GridSquare) |  | the [logging station's](#QSO_Field_STATION_CALLSIGN) 2-character, 4-character, 6-character, or 8-character [Maidenhead Grid Square](#Maidenhead_Locator)<br><br>For 10 or 12 character locators, store the first 8 characters in MY\_GRIDSQUARE and the additional 2 or 4 characters in the [MY\_GRIDSQUARE\_EXT field](#QSO_Field_MY_GRIDSQUARE_EXT) |
| MY\_GRIDSQUARE\_EXT | [GridSquareExt](#GridSquareExt) |  | for a [logging station's](#QSO_Field_STATION_CALLSIGN) 10-character [Maidenhead locator](#Maidenhead_Locator), supplements the [MY\_GRIDSQUARE](#QSO_Field_MY_GRIDSQUARE) field by containing characters 9 and 10.  For a [logging station's](#QSO_Field_STATION_CALLSIGN) 12-character Maidenhead locator, supplements the [MY\_GRIDSQUARE](#QSO_Field_MY_GRIDSQUARE) field by containing characters 9, 10, 11 and 12.<br>Characters 9 and 10 are case-insensitive ASCII letters in the range A-X.  Characters 11 and 12 are [Digits](#Digit) in the range 0 to 9.<br>On export, the field length must be 2 or 4.<br>On import, if the field length is greater than 4, the additional characters must be ignored.<br>Example of exporting the 10-character locator FN01MH42BQ:<br>`<MY_GRIDSQUARE:8>FN01MH42 <MY_GRIDSQUARE_EXT:2>BQ` |
| MY\_IOTA | [IOTARefNo](#IOTARefNo) |  | the [logging station's](#QSO_Field_STATION_CALLSIGN) [IOTA](#XL_RSGB_IOTA) designator, in format CC-XXX, where<br>CC is a member of the [Continent](#Continent_Enumeration) enumeration<br>XXX is the island group designator, where 1 \<= XXX \<= 999  \[use leading zeroes\] |
| MY\_IOTA\_ISLAND\_ID | [PositiveInteger](#PositiveInteger) |  | the [logging station's](#QSO_Field_STATION_CALLSIGN) [IOTA](#XL_RSGB_IOTA) Island Identifier, an 8-digit integer in the range 1 to 99999999 \[leading zeroes optional\] |
| MY\_ITU\_ZONE | [PositiveInteger](#PositiveInteger) |  | the [logging station's](#QSO_Field_STATION_CALLSIGN) [ITU zone](#XL_RSGB_ITU_ZONE_LIST) in the range 1 to 90 (inclusive) |
| MY\_LAT | [Location](#Location) |  | the [logging station's](#QSO_Field_STATION_CALLSIGN) latitude |
| MY\_LON | [Location](#Location) |  | the [logging station's](#QSO_Field_STATION_CALLSIGN) longitude |
| MY\_MORSE\_KEY\_INFO | [String](#String) |  | details of the [logging station's](#QSO_Field_STATION_CALLSIGN) Morse key (e.g. make, model, etc).<br><br>Example:<br>`<MY_MORSE_KEY_INFO:16>Begali Sculpture` |
| MY\_MORSE\_KEY\_TYPE | [Enumeration](#Enumeration) | [Morse Key Type](#Morse_Key_Type_Enumeration) | the [logging station's](#QSO_Field_STATION_CALLSIGN) Morse key type (e.g. straight key, bug, etc).<br><br>Example for a dual-lever paddle:<br>`<MORSE_KEY_TYPE:2>DP` |
| MY\_NAME | [String](#String) |  | the [logging operator's](#QSO_Field_OPERATOR) name |
| MY\_NAME\_INTL | [IntlString](#IntlString) |  | the [logging operator's](#QSO_Field_OPERATOR) name |
| MY\_POSTAL\_CODE | [String](#String) |  | the [logging station's](#QSO_Field_STATION_CALLSIGN) postal code |
| MY\_POSTAL\_CODE\_INTL | [IntlString](#IntlString) |  | the [logging station's](#QSO_Field_STATION_CALLSIGN) postal code |
| MY\_POTA\_REF | [POTARefList](#POTARefList) |  | a comma-delimited list of one or more of the [logging station's](#QSO_Field_STATION_CALLSIGN) POTA ([Parks on the Air](#XL_POTA)) reference(s).<br><br>Examples:<br>`<MY_POTA_REF:6>K-0059 <MY_POTA_REF:7>K-10000 <MY_POTA_REF:40>K-0817,K-4566,K-4576,K-4573,K-4578@US-WY` |
| MY\_RIG | [String](#String) |  | description of the [logging station's](#QSO_Field_STATION_CALLSIGN) equipment |
| MY\_RIG\_INTL | [IntlString](#IntlString) |  | description of the [logging station's](#QSO_Field_STATION_CALLSIGN) equipment |
| MY\_SIG | [String](#String) |  | special interest activity or event |
| MY\_SIG\_INTL | [IntlString](#IntlString) |  | special interest activity or event |
| MY\_SIG\_INFO | [String](#String) |  | special interest activity or event information |
| MY\_SIG\_INFO\_INTL | [IntlString](#IntlString) |  | special interest activity or event information |
| MY\_SOTA\_REF | [SOTARef](#SOTARef) |  | the [logging station's](#QSO_Field_STATION_CALLSIGN) [International SOTA Reference](#XL_SOTA_General_Rules). |
| <a id="MY_STATE"></a>MY\_STATE | [Enumeration](#Enumeration) | ([Primary Administrative Subdivision](#Primary_Administrative_Subdivision), function of [MY\_DXCC](#QSO_Field_MY_DXCC) field's value) | the code for the [logging station's](#QSO_Field_STATION_CALLSIGN) Primary Administrative Subdivision (e.g. US State, JA Island, VE Province) |
| MY\_STREET | [String](#String) |  | the [logging station's](#QSO_Field_STATION_CALLSIGN) street |
| MY\_STREET\_INTL | [IntlString](#IntlString) |  | the [logging station's](#QSO_Field_STATION_CALLSIGN) street |
| MY\_USACA\_COUNTIES | [SecondarySubdivisionList](#SecondarySubdivisionList) |  | two US counties in the case where the [logging station](#QSO_Field_STATION_CALLSIGN) is located on a border between two counties, representing counties that the [contacted station](#QSO_Field_CALL) may claim for the CQ Magazine [USA-CA](#XL_CQ_USA_CA_AWARDS_RULES) award program.  E.g.<br><br>`MA,Franklin:MA,Hampshire` |
| MY\_VUCC\_GRIDS | [GridSquareList](#GridSquareList) |  | two or four adjacent [Maidenhead grid locators](#Maidenhead_Locator), each four or six characters long, representing the [logging station's](#QSO_Field_STATION_CALLSIGN) grid squares that the [contacted station](#QSO_Field_CALL) may claim for the ARRL [VUCC](http://www.arrl.org/vucc) award program.  E.g.<br><br>`EM98,FM08,EM97,FM07` |
| MY\_WWFF\_REF | [WWFFRef](#WWFFRef) |  | the [logging station's](#QSO_Field_STATION_CALLSIGN) WWFF (World Wildlife Flora \& Fauna) reference |
| NAME | [String](#String) |  | the [contacted station's](#QSO_Field_CALL) operator's name |
| NAME\_INTL | [IntlString](#IntlString) |  | the [contacted station's](#QSO_Field_CALL) operator's name |
| NOTES | [MultilineString](#MultilineString) |  | QSO notes<br><br>recommended use: information of interest to the [logging station's operator](#QSO_Field_OPERATOR) |
| NOTES\_INTL | [IntlMultilineString](#IntlMultilineString) |  | QSO notes<br><br>recommended use: information of interest to the [logging station's operator](#QSO_Field_OPERATOR) |
| NR\_BURSTS | [Integer](#Integer) |  | the number of meteor scatter bursts heard by the [logging station](#QSO_Field_STATION_CALLSIGN) with a value greater than or equal to 0 |
| NR\_PINGS | [Integer](#Integer) |  | the number of meteor scatter pings heard by the [logging station](#QSO_Field_STATION_CALLSIGN) with a value greater than or equal to 0 |
| OPERATOR | [String](#String) |  | the logging operator's callsign<br>if [STATION\_CALLSIGN](#QSO_Field_STATION_CALLSIGN) is absent, [OPERATOR](#QSO_Field_OPERATOR) shall be treated as both the [logging station's](#QSO_Field_STATION_CALLSIGN) callsign and the logging operator's callsign |
| OWNER\_CALLSIGN | [String](#String) |  | the callsign of the owner of the station used to log the contact (the<br>callsign of the [OPERATOR's](#QSO_Field_OPERATOR) host)<br>if [OWNER\_CALLSIGN](#QSO_Field_OWNER_CALLSIGN) is absent, [STATION\_CALLSIGN](#QSO_Field_STATION_CALLSIGN) shall be treated as both the [logging station's](#QSO_Field_STATION_CALLSIGN) callsign and the callsign of the owner of the station |
| PFX | [String](#String) |  | the [contacted station's](#QSO_Field_CALL) [WPX](http://www.cqwpx.com/rules/) prefix |
| POTA\_REF | [POTARefList](#POTARefList) |  | a comma-delimited list of one or more of the [contacted station's](#QSO_Field_CALL) POTA ([Parks on the Air](#XL_POTA)) reference(s).<br><br>Examples:<br>`<POTA_REF:6>K-5033 <POTA_REF:13>VE-5082@CA-AB <POTA_REF:40>K-0817,K-4566,K-4576,K-4573,K-4578@US-WY` |
| PRECEDENCE | [String](#String) |  | contest precedence (e.g. for ARRL Sweepstakes) |
| PROP\_MODE | [Enumeration](#Enumeration) | [Propagation Mode](#Propagation_Mode_Enumeration) | QSO propagation mode |
| PUBLIC\_KEY | [String](#String) |  | public encryption key |
| QRZCOM\_QSO\_DOWNLOAD\_DATE | [Date](#Date) |  | date QSO downloaded from [QRZ.COM](#XL_QRZ_COM) logbook |
| QRZCOM\_QSO\_DOWNLOAD\_STATUS | [Enumeration](#Enumeration) | [QSO Download Status](#QSODownloadStatus_Enumeration) | [QRZ.COM](#XL_QRZ_COM) logbook QSO download status |
| QRZCOM\_QSO\_UPLOAD\_DATE | [Date](#Date) |  | the date the QSO was last uploaded to the [QRZ.COM](#XL_QRZ_COM) online service |
| QRZCOM\_QSO\_UPLOAD\_STATUS | [Enumeration](#Enumeration) | [QSO Upload Status](#QSOUploadStatus_Enumeration) | the upload status of the QSO on the [QRZ.COM](#XL_QRZ_COM) online service |
| QSLMSG | [MultilineString](#MultilineString) |  | a message for the [contacted station's operator](#QSO_Field_CALL) to be incorporated in a paper or electronic QSL |
| QSLMSG\_INTL | [IntlMultilineString](#IntlMultilineString) |  | a message for the [contacted station's operator](#QSO_Field_CALL) to be incorporated in a paper or electronic QSL |
| QSLMSG\_RCVD | [MultilineString](#MultilineString) |  | a message addressed to the [logging station's operator](#QSO_Field_STATION_CALLSIGN) incorporated in a paper or electronic QSL |
| QSLRDATE | [Date](#Date) |  | QSL received date<br>(only valid if QSL\_RCVD is Y, I, or V)<br>(V [import-only](#Deprecation)) |
| QSLSDATE | [Date](#Date) |  | QSL sent date<br>(only valid if QSL\_SENT is Y, Q, or I) |
| QSL\_RCVD | [Enumeration](#Enumeration) | [QSL Rcvd](#QSLRcvd_Enumeration) | QSL received status<br><br>instead of V ([import-only](#Deprecation)) use<br>`<`[`CREDIT_GRANTED`](#QSO_Field_CREDIT_GRANTED)`:39>DXCC:card,DXCC_BAND:card,DXCC_MODE:card`<br><br>[Default Value](#default_value): N |
| QSL\_RCVD\_VIA | [Enumeration](#Enumeration) | [QSL Via](#QSLVia_Enumeration) | if QSL\_RCVD is set to 'Y' or 'V', the means by which the QSL was received by the [logging station](#QSO_Field_STATION_CALLSIGN); otherwise, the means by which the [logging station](#QSO_Field_STATION_CALLSIGN) requested or intends to request that the QSL be conveyed.  (Note: 'V' is [import-only](#Deprecation))<br><br>use of M (manager) is [import-only](#Deprecation) |
| QSL\_SENT | [Enumeration](#Enumeration) | [QSL Sent](#QSLSent_Enumeration) | QSL sent status<br><br>[Default Value](#default_value): N |
| QSL\_SENT\_VIA | [Enumeration](#Enumeration) | [QSL Via](#QSLVia_Enumeration) | if QSL\_SENT is set to 'Y', the means by which the QSL was sent by the [logging station](#QSO_Field_STATION_CALLSIGN); otherwise, the means by which the [logging station](#QSO_Field_STATION_CALLSIGN) intends to convey the QSL<br><br>use of M (manager) is [import-only](#Deprecation) |
| QSL\_VIA | [String](#String) |  | the [contacted station's](#QSO_Field_CALL) QSL route |
| QSO\_COMPLETE | [Enumeration](#Enumeration) | [QSO Complete](#QSOComplete_Enumeration) | indicates whether the QSO was complete from the perspective of the [logging station](#QSO_Field_STATION_CALLSIGN)<br>Y - yes<br>N - no<br>NIL - not heard<br>? - uncertain |
| <a id="QSO_DATE"></a>QSO\_DATE | [Date](#Date) |  | date on which the QSO started |
| QSO\_DATE\_OFF | [Date](#Date) |  | date on which the QSO ended |
| QSO\_RANDOM | [Boolean](#Boolean) |  | indicates whether the QSO was random or scheduled |
| QTH | [String](#String) |  | the [contacted station's](#QSO_Field_CALL) city |
| QTH\_INTL | [IntlString](#IntlString) |  | the [contacted station's](#QSO_Field_CALL) city |
| REGION | [Enumeration](#Enumeration) | [Region](#Region_Enumeration) | the [contacted station's](#QSO_Field_CALL) WAE or CQ entity contained within a DXCC entity.<br>the value None indicates that the WAE or CQ entity is the DXCC entity in the DXCC field.<br>nothing can be inferred from the absence of the REGION field |
| RIG | [MultilineString](#MultilineString) |  | description of the [contacted station's](#QSO_Field_CALL) equipment |
| RIG\_INTL | [IntlMultilineString](#IntlMultilineString) |  | description of the [contacted station's](#QSO_Field_CALL) equipment |
| RST\_RCVD | [String](#String) |  | signal report from the [contacted station](#QSO_Field_CALL) |
| RST\_SENT | [String](#String) |  | signal report sent to the [contacted station](#QSO_Field_CALL) |
| RX\_PWR | [Number](#Number) |  | the [contacted station's](#QSO_Field_CALL) transmitter power in Watts with a value greater than or equal to 0 |
| SAT\_MODE | [String](#String) |  | satellite mode - a code representing the satellite's uplink band and downlink band |
| SAT\_NAME | [String](#String) |  | name of satellite |
| SFI | [Integer](#Integer) |  | the solar flux at the time of the QSO in the range 0 to 300 (inclusive). |
| SIG | [String](#String) |  | the name of the [contacted station's](#QSO_Field_CALL) special activity or interest group |
| SIG\_INTL | [IntlString](#IntlString) |  | the name of the [contacted station's](#QSO_Field_CALL) special activity or interest group |
| SIG\_INFO | [String](#String) |  | information associated with the [contacted station's](#QSO_Field_CALL) activity or interest group |
| SIG\_INFO\_INTL | [IntlString](#IntlString) |  | information associated with the [contacted station's](#QSO_Field_CALL) activity or interest group |
| SILENT\_KEY | [Boolean](#Boolean) |  | 'Y' indicates that the [contacted station's](#QSO_Field_CALL) operator is now a Silent Key. |
| SKCC | [String](#String) |  | the [contacted station's](#QSO_Field_CALL) [Straight Key Century Club](#XL_SKCC) (SKCC) member information |
| SOTA\_REF | [SOTARef](#SOTARef) |  | the [contacted station's](#QSO_Field_CALL) [International SOTA Reference](#XL_SOTA_General_Rules). |
| SRX | [Integer](#Integer) |  | contest QSO received serial number with a value greater than or equal to 0 |
| SRX\_STRING | [String](#String) |  | contest QSO received information<br>use [Cabrillo](#XL_CABRILLO) format to convey contest information for which ADIF fields are not specified<br>in the event of a conflict between information in a dedicated contest field and this field, information in the dedicated contest field shall prevail |
| STATE | [Enumeration](#Enumeration) | ([Primary Administrative Subdivision](#Primary_Administrative_Subdivision), function of [DXCC](#QSO_Field_DXCC) field's value) | the code for the [contacted station's](#QSO_Field_CALL) Primary Administrative Subdivision (e.g. US State, JA Island, VE Province) |
| STATION\_CALLSIGN | [String](#String) |  | the logging station's callsign (the callsign used over the air)<br>if STATION\_CALLSIGN is absent, [OPERATOR](#QSO_Field_OPERATOR) shall be treated as both the logging station's callsign and the logging operator's callsign |
| STX | [Integer](#Integer) |  | contest QSO transmitted serial number with a value greater than or equal to 0 |
| STX\_STRING | [String](#String) |  | contest QSO transmitted information<br>use [Cabrillo](#XL_CABRILLO) format to convey contest information for which ADIF fields are not specified<br>in the event of a conflict between information in a dedicated contest field and this field, information in the dedicated contest field shall prevail |
| SUBMODE | [String](#String) | [Submode](#Submode_Enumeration) (function of [MODE](#QSO_Field_MODE) field's value) | QSO Submode<br><br>use [enumeration values](#Submode_Enumeration) for interoperability |
| SWL | [Boolean](#Boolean) |  | indicates that the QSO information pertains to an SWL report |
| TEN\_TEN | [PositiveInteger](#PositiveInteger) |  | [Ten-Ten](#XL_TEN_TEN) number with a value greater than 0 |
| TIME\_OFF | [Time](#Time) |  | HHMM or HHMMSS in UTC<br>in the absence of \<QSO\_DATE\_OFF\>, the QSO duration is less than 24 hours.  For example, the following is a QSO starting at 14 July 2020 23:55 and finishing at 15 July 2020 01:00:<br>`<QSO_DATE:8>20200714 <TIME_ON:4>2355 <TIME_OFF:4>0100` |
| TIME\_ON | [Time](#Time) |  | HHMM or HHMMSS in UTC |
| TX\_PWR | [Number](#Number) |  | the [logging station's](#QSO_Field_STATION_CALLSIGN) power in Watts with a value greater than or equal to 0 |
| UKSMG | [PositiveInteger](#PositiveInteger) |  | the [contacted station's](#QSO_Field_CALL) [UKSMG](https://uksmg.org/) member number with a value greater than 0 |
| USACA\_COUNTIES | [SecondarySubdivisionList](#SecondarySubdivisionList) |  | two US counties in the case where the [contacted station](#QSO_Field_CALL) is located on a border between two counties, representing counties credited to the QSO for the CQ Magazine [USA-CA](#XL_CQ_USA_CA_AWARDS_RULES) award program.  E.g.<br><br>`MA,Franklin:MA,Hampshire` |
| VE\_PROV | [String](#String) |  | [import-only](#Deprecation): use [STATE](#QSO_Field_STATE) instead |
| VUCC\_GRIDS | [GridSquareList](#GridSquareList) |  | two or four adjacent [Maidenhead grid locators](#Maidenhead_Locator), each four or six characters long, representing the [contacted station's](#QSO_Field_CALL) grid squares credited to the QSO for the ARRL [VUCC](http://www.arrl.org/vucc) award program.  E.g.<br><br>`EM98,FM08,EM97,FM07` |
| WEB | [String](#String) |  | the [contacted station's](#QSO_Field_CALL) URL |
| WWFF\_REF | [WWFFRef](#WWFFRef) |  | the [contacted station's](#QSO_Field_CALL) WWFF (World Wildlife Flora \& Fauna) reference |

#### **III.C.2** <a id="Application_defined_Fields"></a>**Application-defined Fields**

Applications may define their own fields.  To avoid naming collisions, such fields must include the name of the logger, converter, or utility that either created or will process the ADIF file in which they appear and the [ADIF PROGRAMID Register](https://adif.org.uk/programids.html) provides a voluntary list of PROGRAMID values.

- [Application-defined Fields in ADI files](#ADI_Application_defined_Fields)
- [Application-defined Fields in ADX files](#ADX_Application_defined_Fields)

#### **III.C.3 User-defined Fields**

A user-defined field is specified by a [USERDEF](#Header_Field_USERDEF) Header field.

- [User-defined Fields in ADI files](#ADI_User_defined_Fields)
- [User-defined Fields in ADX files](#ADX_User_defined_Fields)

---

## **IV. File Formats**

### **IV.A. ADI File Format**

ADI files are text files that are typically exported with a *.adi* file name extension.  Applications should additionally accept files with a *.adif* file name extension.

#### **IV.A.1. ADI Data-Specifiers**

Data-Specifiers used to convey data in an ADI file are composed of a case-independent [field name ](#ADIF_defined_Fields)F, a data length L, and an optional [data type indicator ](#Data_Type_Indicator)T separated by colons and enclosed in angle brackets, followed by data D of length L:

> `<F:L:T>D`

The data length L is a sequence of [ASCII](#XL_ASCII) digits representing an unsigned decimal integer with value greater than or equal to zero.  Leading zeros are [import-only](#Deprecation).

> `<NAME:0>  <NAME:3>Ray`

[Field definitions](#Fields) do not specify a maximum length. ADI-exporting applications can place as much data in a Data-Specifier as they choose. ADI-importing applications can import as much data from a Data-Specifier as they choose.

[Data type indicators](#Data_Type_Indicator) are case insensitive; they are optional, and typically omitted when obvious, e.g.

> `<CALL:4>WF1B`

Fields of type [IntlCharacter](#IntlCharacter), [IntlString](#IntlString), and [IntlMultilineString](#IntlMultilineString) cannot be used in ADI files.

All ADIF-compliant applications must import or export ADI files.

#### <a id="ADI_File_Structure"></a>**IV.A.2. ADI File Structure**

An ADI file begins with an optional Header followed by one or more Records:

> `Header Record Record ... Record`

#### <a id="ADI_Header"></a>**IV.A.3. ADI Header**

A Header begins with any character other than `<` and terminates with a case-insensitive End-Of-Header tag:

> `<EOH>`

If the first character in an ADI file is `<`, it contains no Header. A Header may contain arbitrary text of type [String](#String), as well as zero or more Header-Data-Specifiers, [Data-Specifiers](#ADI_Data_Specifiers) that convey data for a [Header Field](#Header_Fields); in the Header-Data-Specifier:

> `<adif_ver:5>3.0.5`

the [field name](#ADIF_defined_Fields) is `adif_ver`, the data length is 5, and `3.0.5` is the data.

Here's an ADI Header that includes text, and uses [Header Fields ](#Header_Fields)to convey the ADIF version number, the name of the generating application, and the definitions of three user-defined fields:

> `Generated on 2011-11-22 at 02:15:23Z for WN4AZY  <adif_ver:5>3.0.5 <programid:7>MonoLog <USERDEF1:8:N>QRP_ARCI <USERDEF2:19:E>SweaterSize,{S,M,L} <USERDEF3:15>ShoeSize,{5:20} <EOH>`

#### <a id="ADI_Application_defined_Fields"></a>**IV.A.4. Application-defined Fields**

In ADI files, the form of an Application-defined QSO Field is

> `APP_`*`PROGRAMID`*`_`*`FIELDNAME`*

where

- *`PROGRAMID`* is replaced by the name of the logger, converter, or utility that either created or will process the ADIF file in which the Application-defined Field appears
- *`FIELDNAME`* is replaced by an application-defined field name.

`APP_`*`PROGRAMID`*\_*`FIELDNAME`* may **not**

- contain
    - a comma
    - a colon
    - an open-angle-bracket or close-angle-bracket character
    - an open-curly-bracket or close-curly-bracket character
- end with a space character

An application whose name is *MONOLOG* could thus convey the contacted operator's birthday using

> `<APP_MONOLOG_BIRTHDAY:8:D>19470726`

To facilitate importing, display, and editing by other applications, instances of application-defined fields should include the optional [Data Type Indicator](#Data_Type_Indicator), as shown in the above example, which can be for any Data type except [Digit](#Digit) and [Character](#Character).  If a Data type Indicator is not included, the field contents must conform to the [MultilineString](#MultilineString) data type.  Note that the first occurrence of an Application-defined field in a file determines its Data type and subsequent occurrences of the field must not attempt to change that Data type.

#### <a id="ADI_User_defined_Fields"></a>**IV.A.5. User-defined Fields**

In ADI files, the *`n`*<!-- -->th User-defined QSO Field is defined with USERDEF*n* Header field whose HeaderDataSpecifier specifies a field name and, optionally, an enumeration or range:

> `<USERDEF`*`n`*`:`*`L`*`:`*`D`*`>`*`FIELDNAME`*

> `<USERDEF`*`n`*`:`*`L`*`:`*`D`*`>`*`FIELDNAME`*`,{`*`Optional-Enumeration-or-Range`*`}`

where

- *n* is a positive integer
- *L* is the length of the user-defined field name and optional enumeration or range
- *D* is the [Data type indicator](#Data_Type_Indicator), which can be for any Data type except [Digit](#Digit) and [Character](#Character)
- *`FIELDNAME`* is replaced by the user-defined field name
- `{`*`Optional-Enumeration-or-Range`*`}` is enclosed by curly brackets, separated from the preceding user-defined field name by a comma, and may specify
    - a comma-delimited list of values of data type [String](#String), e.g. `SweaterSize,{S,M,L}`
    - a lower bound of type [Number](#Number) followed by a colon followed by a larger upper bound of type [Number](#Number), e.g. `ShoeSize,{5:20}`

*`FIELDNAME`* may **not**

- be an ADIF Field name
- contain
    - a comma
    - a colon
    - an open-angle-bracket or close-angle-bracket character
    - an open-curly-bracket or close-curly-bracket character
- begin or end with a space character

For example,

> `<USERDEF1:3:N>EPC <USERDEF2:19:E>SweaterSize,{S,M,L} <USERDEF3:15:N>ShoeSize,{5:20}`

In a Record, user-defined fields names can directly appear in QSO-Data-Specifiers, e.g.

> `<sweatersize:1>M`

#### <a id="ADI_Record"></a>**IV.A.6. ADI Records**

A Record is one or more QSO-Data-Specifiers, [Data-Specifiers](#ADI_Data_Specifiers) that convey data for a [QSO Field](#QSO_Fields), followed by a case-insensitive End-Of-Record tag

> `<EOR>`

In the QSO-Data-Specifier

> `<CALL:6:S>WN4AZY`

the [field name](#ADIF_defined_Fields) is `CALL`, the data length is 6, the optional data type indicator is S (signifying [String](#String)), and the data is `WN4AZY`.

Within a Record, QSO-Data-Specifiers may appear in any order.\
\
Characters outside QSO-Data-Specifiers and outside End-of-Record tags are ignored.  If the file contains a Header record, characters after the End-of-Header tag and prior to the first QSO-Data-Specifier are also ignored.  This permits the insertion of line break characters to improve readability by users, or the insertion of any other information an ADI-exporting application cares to provide; ADI-importing applications are free to ignore such characters.

A QSO Record describing a QSO with WN4AZY made on May 13, 1996 at 1305Z could look like this

> `<call:6>WN4AZY<band:3>20M<mode:4>RTTY<qso_date:8>19960513<time_on:4>1305<eor>`

or like this:

> `<qso_date:8>19960513 <time_on:4>1305 <call:6>WN4AZY <band:3>20M <mode:4>RTTY <eor>`

If the first character of an ADI file is `<`, it is presumed to be the first character of the first QSO-Data-Specifier of the first QSO Record of an ADI file that does not include a [Header](#ADI_Header).

#### <a id="Sample_ADI_File"></a>**IV.A.7. Sample ADI File**

> `Generated on 2011-11-22 at 02:15:23Z for WN4AZY  <adif_ver:5>3.0.5 <programid:7>monolog <USERDEF1:3:N>EPC <USERDEF2:19:E>SweaterSize,{S,M,L} <USERDEF3:15:N>ShoeSize,{5:20}  <EOH>  <qso_date:8>19900620 <time_on:4>1523 <call:5>VK9NS <band:3>20M <mode:4>RTTY <sweatersize:1>M <shoesize:2>11 <app_monolog_compression:3>off <eor>  <qso_date:8>20101022 <time_on:4>0111 <call:5>ON4UN <band:3>40M <mode:3>PSK <submode:5>PSK63 <epc:5>32123 <app_monolog_compression:3>off <eor>`

### **IV.B.** <a id="ADX_File_Format"></a>**ADX File Format**

An ADX file employs [XML syntax](#XL_W3C_XML) and [UTF-8](#XL_UTF8) encoding and is typically exported with a .adx file name extension.  It comprises a root `ADX` element that contains a `HEADER` element and a `RECORDS` element; the `RECORDS` element contains zero or more `RECORD` elements:

> `<?xml version="1.0" encoding="UTF-8"?> <ADX>`

> `<HEADER><HEADERFIELDNAME>Data</HEADERFIELDNAME> ... <HEADERFIELDNAME>Data</HEADERFIELDNAME></HEADER> <RECORDS>`

> `<RECORD><QSOFIELDNAME>Data</QSOFIELDNAME> ... <QSOFIELDNAME>Data</QSOFIELDNAME></RECORD> <RECORD><QSOFIELDNAME>Data</QSOFIELDNAME> ... <QSOFIELDNAME>Data</QSOFIELDNAME></RECORD> ... <RECORD><QSOFIELDNAME>Data</QSOFIELDNAME> ... <QSOFIELDNAME>Data</QSOFIELDNAME></RECORD>`

> `</RECORDS>`

> `</ADX>`

where `HEADERFIELDNAME` can be any field permitted in a `HEADER` element, and `QSOFIELDNAME` can be a name of any field permitted in a `RECORD` element.

In ADX files,

- [data type indicators](#Data_Type_Indicator) only appear in [Application-defined fields](#ADX_Application_defined_Fields) and [User-defined fields](#ADX_User_defined_Fields).
- all element and attribute names are upper case

ADIF-compliant applications need not import or export ADX files.

#### <a id="XML_Constructs"></a>**IV.B.1. Permissible XML Constructs**

XML namespaces and processing instructions in ADX files are ignored.  CDATA sections must not be present within elements representing ADIF fields.

Document declarations (`<!DOCTYPE ...`) and entities other than those predefined in XML are not permitted; `&amp;` is allowed, for example, but `&topband;` is not allowed.

#### <a id="ADX_Application_defined_Fields"></a>**IV.B.2. Application-defined Fields**

In ADX files, an Application-defined QSO Field employs the form

> `<APP PROGRAMID="`*`PROGRAMID`*`" FIELDNAME="`*`FIELDNAME`*`" TYPE="`*`DATATYPEINDICATOR`*`">`*`DATA`*`</APP>`

where

- *`PROGRAMID`* is replaced by the name of the logger, converter, or utility that either created or will process the ADIF file in which the Application-defined Field appears
- *`FIELDNAME`* is replaced by an application-defined field name
- *`DATATYPEINDICATOR`* is replaced by the [data type indicator](#Data_Type_Indicator) , which can be for any Data type except [Digit](#Digit), [Character](#Character), or [IntlCharacter](#IntlCharacter).  Note that the first occurrence of an Application-defined field in a file determines its Data type and subsequent occurrences of the field must not attempt to change that Data type
- *`DATA`* is replaced by the data being conveyed

An application whose name is *MONOLOG* could thus convey the contacted operator's birthday with

> `<APP PROGRAMID="MONOLOG" FIELDNAME="BIRTHDAY" TYPE="d">19470726</APP>`

#### <a id="ADX_User_defined_Fields"></a>**IV.B.3. User-defined Fields**

In ADX files, the *`n`*<!-- -->th User-defined QSO Field is defined in the Header by

> `<USERDEF FIELDID="`*`n`*`" TYPE="`*`DATATYPEINDICATOR`*`" ENUM="{`*`A,B, ... N`*`}" RANGE="{`*`LOWERBOUND:UPPERBOUND`*`}">`*`FIELDNAME`*`</USERDEF>`

where

- *n* is a positive unsigned integer
- *`DATATYPEINDICATOR`* is replaced by the [data type indicator](#Data_Type_Indicator) , which can be for any Data type except [Digit](#Digit), [Character](#Character), or [IntlCharacter](#IntlCharacter)
- *`A,B, ... N`*` is` a comma-delimited list of values of data type [String](#String)
- *`LOWERBOUND:UPPERBOUND`* specifies a lower bound of type [Number](#Number) followed by a colon followed by a larger upper bound of type [Number](#Number)
- `ENUM` and `RANGE` are optional, but must not both be present in the same definition.
- *`FIELDNAME`* is replaced by a user-defined field name in uppercase

> `<HEADER>`

> `...  <USERDEF FIELDID="1" TYPE="N">EPC</USERDEF> <USERDEF FIELDID="2" TYPE="E" ENUM="{S,M,L}">SWEATERSIZE</USERDEF> <USERDEF FIELDID="3" TYPE="N" RANGE="{5:20}">SHOESIZE</USERDEF> ...`

> `</HEADER>`

In a Record, user-defined fields are conveyed using the form

> `<USERDEF FIELDNAME="`*`FIELDNAME`*`">`*`DATA`*`</USERDEF>`

where *`FIELDNAME`* is the name of a user-defined field defined in the Header and *`DATA`* is replaced by the data being conveyed, e.g.

> `<RECORDS>`

> `... <RECORD>`

> `... <USERDEF FIELDNAME="EPC">32123</USERDEF> <USERDEF FIELDNAME="SweaterSize">M</USERDEF> <USERDEF FIELDNAME="ShoeSize">11</USERDEF> ...`

> `</RECORD>`

> `</RECORDS>`

If a Data Type Indicator is included in a user defined field in a Record, the Data Type Indicator is ignored.

#### <a id="Sample_ADX_File"></a>**IV.B.4. Sample ADX File**

`<?xml version="1.0" encoding="UTF-8"?> <ADX>`

> `<HEADER>`

> `<!--Generated on 2011-11-22 at 02:15:23Z for WN4AZY--> <ADIF_VER>3.0.5</ADIF_VER> <PROGRAMID>monolog</PROGRAMID> <USERDEF FIELDID="1" TYPE="N">EPC</USERDEF> <USERDEF FIELDID="2" TYPE="E" ENUM="{S,M,L}">SWEATERSIZE</USERDEF> <USERDEF FIELDID="3" TYPE="N" RANGE="{5:20}">SHOESIZE</USERDEF>`

> `</HEADER> <RECORDS>`

> `<RECORD>`

> `<QSO_DATE>19900620</QSO_DATE> <TIME_ON>1523</TIME_ON> <CALL>VK9NS</CALL> <BAND>20M</BAND> <MODE>RTTY</MODE> <USERDEF FIELDNAME="SWEATERSIZE">M</USERDEF> <USERDEF FIELDNAME="SHOESIZE">11</USERDEF> <APP PROGRAMID="MONOLOG" FIELDNAME="Compression" TYPE="s">off</APP>`

> `</RECORD> <RECORD>`

> `<QSO_DATE>20101022</QSO_DATE> <TIME_ON>0111</TIME_ON> <CALL>ON4UN</CALL> <BAND>40M</BAND> <MODE>PSK</MODE> <SUBMODE>PSK63</SUBMODE> <USERDEF FIELDNAME="EPC">32123</USERDEF> <APP PROGRAMID="MONOLOG" FIELDNAME="COMPRESSION" TYPE="s">off</APP>`

> `</RECORD>`

> `</RECORDS>`

`</ADX>`

#### **IV.B.5. ADX XML Schema**

XML Schemas for ADX are available - see [ADX Schemas](ADIF_318_resources.htm#ADXSchemas).

---

## **V.** <a id="ADIF_Resources"></a>**ADIF Resources**

The following resources supplement the ADIF specification.

### **V.A.** <a id="ADX_Schemas"></a>**ADX Schemas**

Two XML Schemas are provided for validating the ADX format files.  For details, see the section [ADX Schemas](ADIF_318_resources.htm#ADXSchemas) in the [ADIF Resources](ADIF_318_resources.htm) document.

### **V.B.** <a id="Implementation_Notes"></a>**Implementation Notes**

Implementation notes discussing the ADIF Number Data Type, ADI Field Length specifiers, and minimum fields are available in the [ADIF Resources](ADIF_318_resources.htm) document section [Implementation Notes](ADIF_318_resources.htm#ADIFImplementationNotes).

### **V.C. Data Files Exported from ADIF Specification Tables**

Machine-readable files containing data exported from the ADIF Specification's tables are available so that developers of ADIF-related software can use them to generate (for example) program data or SQL files.  The formats provided are:

- Extensible Markup Language (XML, file type .xml)
- Tab-separated values (TSV, file type .tsv)
- Comma-separated values (CSV, file type .csv)
- Microsoft™ Excel™ Workbook (file type .xlsx)
- Apache™ OpenOffice™ Calc (file type .ods)
- JavaScript Object Notation (JSON, file type .json)

A ZIP archive that includes the files is available from

https://adif.org.uk/*version*/resources

where *version* is the ADIF version as a 3-digit number.  For example, for ADIF 3.1.8, the link is https://adif.org.uk/318/resources\
\
For more information, see [Data Files Exported from ADIF Specification Tables](ADIF_318_resources.htm#AdifExports) in the ADIF Resources document.

### **V.D. Test QSO Files based on ADIF Specification Tables**

ADIF files containing test QSOs based on data exported from the ADIF Specification's tables are available as:

- ADIF ADI (.adi)
- ADIF ADI (.adx)

A ZIP archive that includes the files is available from

https://adif.org.uk/*version*/resources

where *version* is the ADIF version as a 3-digit number.  For example, for ADIF 3.1.8, the link is https://adif.org.uk/318/resources\
\
For more information, see [Test QSO Files based on ADIF Specification Tables](ADIF_318_resources.htm#AdifTestQsos) in the ADIF Resources document.

---

## **VI. External Links**

1. [ADIF Developers group](https://groups.io/g/adifdev) (ADIFDev)
2. [ADIF Voting group](https://groups.io/g/adifvoting) (ADIFVoting)
3. [ARI Associazione Radioamatori Italiani](https://www.ari.it/)
4. [ARRL](http://www.arrl.org/)
5. [ARRL Contests](https://contests.arrl.org/)
6. [ARRL Country Lists \& Prefixes](http://www.arrl.org/country-lists-prefixes)
7. [ARRL EME contest](https://www.arrl.org/eme-contest)
8. [ARRL Section Abbreviations](http://www.arrl.org/section-abbreviations)
9. [ARSI Amateur Radio Society of India (The)](https://arsi.info/)
10. [ARSI VU-DX Contest](https://arsi.info/dxcontest/)
11. [ARSI Worked All VU Award](https://arsi.info/awards-wavu/)
12. [ASCII Codes Table](https://ascii.cl/)
13. [Cabrillo](https://wwrof.org/cabrillo/)
14. [Club Log](https://clublog.org/about.php)
15. [Coded orthogonal frequency-division multiplexing television](https://www.aicodix.de/cofdmtv/)
16. [County Hunter Counties](https://countyhunter.com/counties.htm)
17. [CQ Amateur Radio](https://web.archive.org/web/20240119065805/https://cq-amateur-radio.com/)
18. [CQ USA-CA Awards Official Rules](https://web.archive.org/web/20240119065802/https://cq-amateur-radio.com/cq_awards/cq_usa_ca_awards/cq_usa_ca_awards.html)
19. [CQ WAZ List](https://cqww.com/cq_waz_list.htm)
20. [CVA DX](https://cvadx.org/)
21. [CWops](https://cwops.org/)
22. [DARC Deutschen Amateur-Radio-Club e.V.](https://www.darc.de/home/)
23. [DARC Community Logbook (DCL)](https://www.darc.de/en/der-club/referate/committee-dx/diplome/darc-community-logbook-dcl/)
24. [DMC Digital Modes Club](https://web.archive.org/web/20240101202809/http://www.digital-modes-club.org/)
25. [DRCG DL-DX RTTY Contest Group](https://drcg.de/en/)
26. [eQSL](https://eqsl.cc/qslcard/About.cfm/)
27. [eQSL.cc Computer-to-Computer QSO Verification System](https://www.eqsl.cc/qslcard/VerifyQSO.txt)
28. [Extensible Markup Language (XML) 1.0](https://www.w3.org/TR/REC-xml/)
29. [FIPS 6-4](http://adif.org.uk/resources/FIPS%206-4%20states%2020140128.txt) (Last available copy 2014-01-28)
30. [FREEDATA: Open-source, customizable platform for transmitting data](https://wiki.freedata.app/en)
31. [FreeDV: Open Source Amateur Digital Voice](https://freedv.org/)
32. [FSQCall protocol](https://www.qsl.net/zl1bpu/MFSK/FSQweb.htm)
33. [FT4 and FT8 Communication Protocols](https://wsjt.sourceforge.io/FT4_FT8_QEX.pdf)
34. [FT4 Protocol for Digital Contesting (The)](https://wsjt.sourceforge.io/FT4_Protocol.pdf)
35. [HA-DX Contest](https://ha-dx.com/en/)
36. [HAMLOG.EU](https://hamlog.eu/)
37. [HamQTH.com API](https://www.hamqth.com/developers.php)
38. [HRDLOG.net](https://hrdlog.net/)
39. [IARC Israel Amateur Radio Club](https://www.iarc.org/)
40. [IARU International Amateur Radio Union](https://www.iaru.org)
41. [ICWC International CW Council](https://internationalcwcouncil.org/)
42. [INC International Naval Contest](https://www.marinefreunde.com/eng/inc.html)
43. [ISO 3166-2](https://www.iso.org/obp/ui/#iso:pub:PUB500001:en)
44. [ISO 3166-2: Argentina](https://www.iso.org/obp/ui/#iso:code:3166:AR)
45. [ISO 3166-2: Brazil](https://www.iso.org/obp/ui/#iso:code:3166:BR)
46. [ISO 3166-2: Chile](https://www.iso.org/obp/ui/#iso:code:3166:CL)
47. [ISO 3166-2: Cuba](https://www.iso.org/obp/ui/#iso:code:3166:CU)
48. [ISO 3166-2: France](https://www.iso.org/obp/ui/#iso:code:3166:FR)
49. [ISO 3166-2: Germany](https://www.iso.org/obp/ui/#iso:code:3166:DE)
50. [ISO 3166-2: India](https://www.iso.org/obp/ui/#iso:code:3166:IN)
51. [ISO 3166-2: Ireland](https://www.iso.org/obp/ui/#iso:code:3166:EI)
52. [ISO 3166-2: Italy](https://www.iso.org/obp/ui/#iso:code:3166:IT)
53. [ISO 3166-2: Mexico](https://www.iso.org/obp/ui/#iso:code:3166:MX)
54. [ISO 3166-2: Netherlands](https://www.iso.org/obp/ui/#iso:code:3166:NL)
55. [ISO 3166-2: New Zealand](https://www.iso.org/obp/ui/#iso:code:3166:NZ)
56. [ISO 3166-2: Norway](https://www.iso.org/obp/ui/#iso:code:3166:NO)
57. [ISO 3166-2: Papua New Guinea](https://www.iso.org/obp/ui/#iso:code:3166:PG)
58. [ISO 3166-2: Paraguay](https://www.iso.org/obp/ui/#iso:code:3166:PY)
59. [ISO 3166-2: Philippines](https://www.iso.org/obp/ui/#iso:code:3166:PH)
60. [ISO 3166-2: Romania](https://www.iso.org/obp/ui/#iso:code:3166:RO)
61. [ISO 3166-2: Spain](https://www.iso.org/obp/ui/#iso:code:3166:ES)
62. [ISO 3166-2: Sweden](https://www.iso.org/obp/ui/#iso:code:3166:SE)
63. [ISO 3166-2: Uruguay](https://www.iso.org/obp/ui/#iso:code:3166:UY)
64. [JARL Japan Amateur Radio League](https://www.jarl.org/English/)
65. [JS8Call Description](http://js8call.com/)
66. [JTDX website](https://sourceforge.net/projects/jtdx/) (T10 mode)
67. [K1USN Radio Club](http://k1usn.com/)
68. [K1USN Slow Speed Open](http://k1usn.com/sso.html)
69. [K1USN Slow Speed Test](http://k1usn.com/sst.html)
70. [M17 Open Source Amateur Radio](https://m17project.org)
71. [MDXA Magnolia DX Association](https://mdxa.org/)
72. [NZART New Zealand Association of Radio Transmitters](https://www.nzart.org.nz/)
73. [NZART Regions Award](https://nzart.org.nz/activities/awards/nzr-new-zealand-regions-award/)
74. [NZART Counties Award North Island Counties](http://adif.org.uk/resources/nzart-nz-counties-north-is-log.pdf) (Last available copy 2020-01-26 from Wayback Machine web archive)
75. [NZART Counties Award South Island Counties](http://adif.org.uk/resources/nzart-nz-counties-south-is-log.pdf) (Last available copy 2020-01-26 from Wayback Machine web archive)
76. [OFDM: Orthogonal Frequency-Division Multiplexing](https://en.wikipedia.org/wiki/Orthogonal_frequency-division_multiplexing)
77. [Open Season Ten Meter QSO Party](https://www.ten-ten.org/qso-party-rules/)
78. [ORARI Banggai DX Contest](https://banggaidxcontest.com/)
79. [ORARI Bekasi Merdeka Contest](https://bmc.orari-kotabekasi.com/)
80. [ORARI DX Contest](https://www.oraricontest.id/)
81. [Portugal Day Contest](https://portugaldaycontest.rep.pt/rules.php)
82. [POTA Parks on the Air](https://parksontheair.com/)
83. [POTA Parks on the Air Documentation](https://docs.pota.app)
84. [POTA Parks on the Air References lookup/search](https://pota.app/#/)
85. [POTA Parks on the Air References as CSV](https://pota.app/all_parks_ext.csv)
86. [Pro Contest Club CW Contest Rules](https://proradiocontestclub.com/PCC%20Rules.html)
87. [QRZ.COM](https://www.qrz.com/)
88. [RFBitBanger and SCAMP by Dr. Dan Marks (The)](https://www.qrz.com/articles/node_1692683709)
89. [RSGB Radio Society of Great Britain](https://rsgb.org/)
90. [RSGB IOTA](https://www.iota-world.org/)
91. [RSGB ITU Zone List](https://www.rsgbshop.org/acatalog/PDF/Worked_ITU_Zones_ITU_Zones_List.pdf)
92. [rttycontesting.com](https://www.rttycontesting.com/)
93. [SKCC Straight Key Century Club](https://www.skccgroup.com/)
94. [SOTA General Rules](https://www.sota.org.uk/Joining-In/General-Rules)
95. [TAG Tambov award group](http://rdaward.org/rda_eng.htm)
96. [TARA Troy Amateur Radio Association](https://www.n2ty.org/)
97. [Ten Ten International](https://www.ten-ten.org/)
98. [UARL Ukrainian Amateur Radio League](http://www.uarl.org.ua/index.php/english)
99. [UARL URDA List](https://uarl.info/page/urda)
100. [Unicode Consortium](http://unicode.org/) (The)
101. [URE Unión de Radioaficionados Españoles](https://www.ure.es/)
102. [URE Unión de Radioaficionados Españoles Awards](https://diplomas.ure.es)
103. [URE Unión de Radioaficionados Españoles DME List](https://diplomas.ure.es/downloads/dxcc-province-dme.xlsx)
104. [UTF-8 and Unicode](https://www.utf8.com/)
105. [Vermont QSO Party](https://www.ranv.org/vtqso.html)
106. [WAB Worked All Britain](https://wab.intermip.net/default.php)
107. [Winter Field Day](https://winterfieldday.org/)
108. [Wireless Institute of Australia](https://wia.org.au/) (WIA)
109. [World Wide Digi DX Contest](https://ww-digi.com/)
110. [World Wide Flora \& Fauna in Amateur Radio](https://wwff.co/)
111. [WSJT-X Software](https://wsjt.sourceforge.io/wsjtx.html)
112. [YODX HF contest](https://www.yodx.ro/)
