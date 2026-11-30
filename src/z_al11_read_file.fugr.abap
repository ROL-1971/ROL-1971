*&---------------------------------------------------------------------*
*& Function module Z_AL11_READ_FILE  (function group ZAL11)
*&---------------------------------------------------------------------*
*& Reads a file from the application server (AL11) and returns its
*& content. Background-safe: no dialog, no GUI, no WRITE, no
*& CALL SCREEN - errors are returned as exceptions, so the caller
*& (a report running as job in SM36/SM37, a BAdI, an RFC) can log them.
*&
*& Setup (SE37):
*&   1. Create function group ZAL11 (SE80), paste this FM into it.
*&   2. Optional: Attributes -> Remote-Enabled Module to call via RFC.
*&      Then the interface must use only by-value parameters (it does).
*&
*& Authorization: S_DATASET (activity 33 = read), program name of the
*& caller (or the function group main program SAPLZAL11), file name.
*&---------------------------------------------------------------------*

FUNCTION z_al11_read_file.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(IV_FILENAME)     TYPE  STRING OPTIONAL
*"     VALUE(IV_LOGICAL_FILE) TYPE  FILENAME-FILEINTERN OPTIONAL
*"     VALUE(IV_BINARY)       TYPE  ABAP_BOOL DEFAULT ABAP_FALSE
*"     VALUE(IV_CODEPAGE)     TYPE  STRING DEFAULT 'UTF-8'
*"     VALUE(IV_MAX_LINES)    TYPE  I DEFAULT 0
*"     VALUE(IV_SKIP_LINES)   TYPE  I DEFAULT 0
*"  EXPORTING
*"     VALUE(ET_LINES)        TYPE  STRING_TABLE
*"     VALUE(EV_CONTENT)      TYPE  XSTRING
*"     VALUE(EV_LINE_COUNT)   TYPE  I
*"     VALUE(EV_FILENAME)     TYPE  STRING
*"     VALUE(EV_MESSAGE)      TYPE  STRING
*"  EXCEPTIONS
*"      NO_FILENAME
*"      LOGICAL_FILE_ERROR
*"      NO_AUTHORITY
*"      OPEN_ERROR
*"      READ_ERROR
*"----------------------------------------------------------------------
* IV_FILENAME      physical path, e.g. /nfs/a248_sap/SI4/Kardex/Historique/x.csv
* IV_LOGICAL_FILE  alternative: logical file name from transaction FILE
* IV_BINARY        X -> raw bytes in EV_CONTENT, otherwise text in ET_LINES
* IV_CODEPAGE     'UTF-8' (default), 'NON-UNICODE' (system codepage), ...
* IV_MAX_LINES     0 = all lines (text mode only)
* IV_SKIP_LINES    e.g. 1 to skip a header line (text mode only)

  DATA lv_file   TYPE string.
  DATA lv_name   TYPE c LENGTH 255.
  DATA lv_line   TYPE string.
  DATA lv_chunk  TYPE xstring.
  DATA lv_rc     TYPE i.
  DATA lv_len    TYPE i.
  DATA lv_skip   TYPE i.
  DATA lx_auth   TYPE REF TO cx_sy_file_authority.
  DATA lx_file   TYPE REF TO cx_sy_file_access_error.
  DATA lx_conv   TYPE REF TO cx_sy_conversion_error.

  CLEAR: et_lines, ev_content, ev_line_count, ev_filename, ev_message.

  " ---- resolve file name --------------------------------------------
  IF iv_filename IS NOT INITIAL.
    lv_file = iv_filename.
  ELSEIF iv_logical_file IS NOT INITIAL.
    CALL FUNCTION 'FILE_GET_NAME'
      EXPORTING
        logical_filename = iv_logical_file
      IMPORTING
        file_name        = lv_name
      EXCEPTIONS
        file_not_found   = 1
        OTHERS           = 2.
    IF sy-subrc <> 0.
      ev_message = |Logical file { iv_logical_file } cannot be resolved|.
      RAISE logical_file_error.
    ENDIF.
    lv_file = lv_name.
  ELSE.
    ev_message = 'No file name supplied'.
    RAISE no_filename.
  ENDIF.

  lv_file     = condense( lv_file ).
  ev_filename = lv_file.

  " ---- open ----------------------------------------------------------
  TRY.
      IF iv_binary = abap_true.
        OPEN DATASET lv_file FOR INPUT IN BINARY MODE.
      ELSE.
        OPEN DATASET lv_file FOR INPUT IN TEXT MODE
             ENCODING DEFAULT IGNORING CONVERSION ERRORS.
        " codepage other than UTF-8 -> use the class-free variant below
        IF sy-subrc = 0 AND iv_codepage <> 'UTF-8'.
          CLOSE DATASET lv_file.
          OPEN DATASET lv_file FOR INPUT IN LEGACY TEXT MODE
               IGNORING CONVERSION ERRORS.
        ENDIF.
      ENDIF.
    CATCH cx_sy_file_authority INTO lx_auth.
      ev_message = lx_auth->get_text( ).
      RAISE no_authority.
    CATCH cx_sy_file_access_error INTO lx_file.
      ev_message = lx_file->get_text( ).
      RAISE open_error.
  ENDTRY.

  IF sy-subrc <> 0.
    ev_message = |Cannot open { lv_file } (sy-subrc { sy-subrc })|.
    RAISE open_error.
  ENDIF.

  " ---- read ----------------------------------------------------------
  TRY.
      IF iv_binary = abap_true.
        DO.
          CLEAR: lv_chunk, lv_len.
          READ DATASET lv_file INTO lv_chunk MAXIMUM LENGTH 65536 ACTUAL LENGTH lv_len.
          IF lv_len > 0.
            CONCATENATE ev_content lv_chunk(lv_len) INTO ev_content IN BYTE MODE.
          ENDIF.
          IF sy-subrc <> 0.
            EXIT.
          ENDIF.
        ENDDO.
        ev_line_count = xstrlen( ev_content ).     " = number of bytes
      ELSE.
        DO.
          READ DATASET lv_file INTO lv_line.
          lv_rc = sy-subrc.
          IF lv_rc <> 0.
            EXIT.
          ENDIF.
          IF lv_skip < iv_skip_lines.
            lv_skip = lv_skip + 1.
            CONTINUE.
          ENDIF.
          APPEND lv_line TO et_lines.
          IF iv_max_lines > 0 AND lines( et_lines ) >= iv_max_lines.
            EXIT.
          ENDIF.
        ENDDO.
        ev_line_count = lines( et_lines ).
      ENDIF.
    CATCH cx_sy_file_access_error INTO lx_file.
      ev_message = lx_file->get_text( ).
      CLOSE DATASET lv_file.
      RAISE read_error.
    CATCH cx_sy_conversion_error INTO lx_conv.
      ev_message = lx_conv->get_text( ).
      CLOSE DATASET lv_file.
      RAISE read_error.
  ENDTRY.

  CLOSE DATASET lv_file.
  ev_message = |{ ev_line_count } { COND string( WHEN iv_binary = abap_true THEN 'bytes' ELSE 'lines' ) } read from { lv_file }|.

ENDFUNCTION.


*&---------------------------------------------------------------------*
*& Function module Z_AL11_LIST_FILES  (function group ZAL11)
*&---------------------------------------------------------------------*
*& Lists the entries of an application-server directory (AL11).
*& Background-safe (no dialog/GUI). No standard directory FM is used:
*& "ls -1p <dir>" is started through the FILTER addition of
*& OPEN DATASET (same technique as ZMM_CREATE_KARDEX_DIR) and its
*& output is read line by line. /dev/null is the dummy dataset, as ls
*& ignores its input.
*&
*& Prerequisites:
*&   - Unix/Linux application server
*&   - S_DATASET for the caller: activity 33 + A7 (read with filter),
*&     file name /dev/null (and the directory)
*&---------------------------------------------------------------------*

FUNCTION z_al11_list_files.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(IV_DIRECTORY)    TYPE  STRING
*"     VALUE(IV_MASK)         TYPE  STRING DEFAULT '*'
*"     VALUE(IV_WITH_DIRS)    TYPE  ABAP_BOOL DEFAULT ABAP_FALSE
*"  EXPORTING
*"     VALUE(ET_FILES)        TYPE  STRING_TABLE
*"     VALUE(EV_COUNT)        TYPE  I
*"     VALUE(EV_MESSAGE)      TYPE  STRING
*"  EXCEPTIONS
*"      NO_DIRECTORY
*"      INVALID_NAME
*"      NO_AUTHORITY
*"      LIST_ERROR
*"----------------------------------------------------------------------
* IV_DIRECTORY  e.g. /nfs/a248_sap/SI4/Kardex/Historique
* IV_MASK       ABAP pattern for CP, e.g. '*.csv' (default: all)
* IV_WITH_DIRS  X -> sub directories are returned too (suffix '/')
* ET_FILES      plain names (no path)

  DATA lv_dir  TYPE string.
  DATA lv_cmd  TYPE string.
  DATA lv_line TYPE string.
  DATA lv_null TYPE string VALUE '/dev/null'.
  DATA lx_auth TYPE REF TO cx_sy_file_authority.
  DATA lx_file TYPE REF TO cx_sy_file_access_error.

  CLEAR: et_files, ev_count, ev_message.

  IF iv_directory IS INITIAL.
    ev_message = 'No directory supplied'.
    RAISE no_directory.
  ENDIF.

  lv_dir = replace( val = condense( iv_directory ) regex = `/{2,}` with = `/` occ = 0 ).
  IF strlen( lv_dir ) > 1.
    lv_dir = replace( val = lv_dir regex = `/$` with = `` ).
  ENDIF.

  " the path goes into a shell command -> allow only harmless characters
  IF NOT matches( val = lv_dir regex = `/[A-Za-z0-9_./-]*` ).
    ev_message = |Directory { lv_dir } contains forbidden characters|.
    RAISE invalid_name.
  ENDIF.
  IF contains( val = lv_dir sub = `..` ).
    ev_message = 'Directory must not contain ..'.
    RAISE invalid_name.
  ENDIF.

  lv_cmd = |ls -1p { lv_dir }|.

  TRY.
      OPEN DATASET lv_null FOR INPUT IN TEXT MODE
           ENCODING DEFAULT FILTER lv_cmd.
    CATCH cx_sy_file_authority INTO lx_auth.
      ev_message = lx_auth->get_text( ).
      RAISE no_authority.
    CATCH cx_sy_file_access_error INTO lx_file.
      ev_message = lx_file->get_text( ).
      RAISE list_error.
  ENDTRY.
  IF sy-subrc <> 0.
    ev_message = |Cannot list { lv_dir } (sy-subrc { sy-subrc })|.
    RAISE list_error.
  ENDIF.

  DO.
    READ DATASET lv_null INTO lv_line.
    IF sy-subrc <> 0.
      EXIT.
    ENDIF.
    IF lv_line IS INITIAL.
      CONTINUE.
    ENDIF.
    IF lv_line CS 'ls: ' AND lv_line CS 'cannot access'.     " ls error text
      CLOSE DATASET lv_null.
      ev_message = lv_line.
      RAISE list_error.
    ENDIF.
    IF lv_line CP '*/' AND iv_with_dirs = abap_false.
      CONTINUE.
    ENDIF.
    IF iv_mask IS NOT INITIAL AND iv_mask <> '*' AND lv_line NP iv_mask.
      CONTINUE.
    ENDIF.
    APPEND lv_line TO et_files.
  ENDDO.
  CLOSE DATASET lv_null.

  ev_count   = lines( et_files ).
  ev_message = |{ ev_count } entries in { lv_dir }|.

ENDFUNCTION.
