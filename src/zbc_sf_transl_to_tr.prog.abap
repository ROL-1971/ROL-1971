*&---------------------------------------------------------------------*
*& Report ZBC_SF_TRANSL_TO_TR
*&---------------------------------------------------------------------*
*& Adds the translation of a Smart Form to a transport request.
*&
*& Translations done in SE63 (Smart Forms: object type SSFO) are not
*& part of the normal form transport entry. They are transported with
*& the translation object   LANG SSFO <form name>   (the same entry
*& SE63 creates via "Translation -> Transport"). Optionally the form
*& itself (R3TR SSFO) is added as well, e.g. for the first transport.
*&
*& Selection:
*&   - Smart form name(s)
*&   - Transport request (modifiable, Workbench)
*&   - Test mode: only lists what would be added
*&---------------------------------------------------------------------*
REPORT zbc_sf_transl_to_tr.

TABLES: stxfadm.

PARAMETERS:
  p_trkorr TYPE e070-trkorr OBLIGATORY MATCHCODE OBJECT trsv_request_list,
  p_form   TYPE stxfadm-formname,
  p_lang   AS CHECKBOX DEFAULT 'X',
  p_ssfo   AS CHECKBOX DEFAULT ' ',
  p_test   AS CHECKBOX DEFAULT 'X'.

SELECT-OPTIONS s_form FOR stxfadm-formname.

START-OF-SELECTION.
  PERFORM main.

FORM main.
  DATA: lt_forms TYPE STANDARD TABLE OF stxfadm-formname,
        lv_form  TYPE stxfadm-formname,
        lt_keys  TYPE STANDARD TABLE OF e071k,
        lt_objs  TYPE STANDARD TABLE OF e071,
        ls_obj   TYPE e071,
        ls_req   TYPE e070,
        lv_cnt   TYPE i.

  IF p_form IS NOT INITIAL.
    s_form-sign = 'I'. s_form-option = 'EQ'. s_form-low = p_form.
    APPEND s_form.
  ENDIF.
  IF s_form[] IS INITIAL.
    MESSAGE 'Enter at least one Smart Form name' TYPE 'S' DISPLAY LIKE 'E'.
    RETURN.
  ENDIF.

  " Request must be modifiable
  SELECT SINGLE * FROM e070 INTO ls_req WHERE trkorr = p_trkorr.
  IF sy-subrc <> 0 OR ls_req-trstatus <> 'D'.
    MESSAGE |Request { p_trkorr } not found or not modifiable| TYPE 'S' DISPLAY LIKE 'E'.
    RETURN.
  ENDIF.

  " Existing forms only
  SELECT formname FROM stxfadm INTO TABLE lt_forms
    WHERE formname IN s_form AND active = 'A' ##TOO_MANY_ITAB_FIELDS.
  IF sy-subrc <> 0.
    SELECT formname FROM stxfadm INTO TABLE lt_forms WHERE formname IN s_form.
  ENDIF.
  IF lt_forms IS INITIAL.
    MESSAGE 'No Smart Form found for the selection' TYPE 'S' DISPLAY LIKE 'E'.
    RETURN.
  ENDIF.

  LOOP AT lt_forms INTO lv_form.
    IF p_lang = abap_true.
      CLEAR ls_obj.
      ls_obj-pgmid    = 'R3TR'.
      ls_obj-object   = 'LANG'.        " translation object
      ls_obj-obj_name = |SSFO{ lv_form }|.  " LANG key: <type><name>
      ls_obj-objfunc  = space.
      APPEND ls_obj TO lt_objs.
    ENDIF.
    IF p_ssfo = abap_true.
      CLEAR ls_obj.
      ls_obj-pgmid    = 'R3TR'.
      ls_obj-object   = 'SSFO'.
      ls_obj-obj_name = lv_form.
      APPEND ls_obj TO lt_objs.
    ENDIF.
  ENDLOOP.

  LOOP AT lt_objs INTO ls_obj.
    WRITE: / ls_obj-pgmid, ls_obj-object, ls_obj-obj_name.
  ENDLOOP.
  IF p_test = abap_true.
    WRITE: / 'Test mode - nothing added to', p_trkorr.
    RETURN.
  ENDIF.

  CALL FUNCTION 'TR_APPEND_TO_COMM_OBJECTS_KEYS'
    EXPORTING
      wi_simulation              = space
      wi_suppress_key_check      = space
      wi_trkorr                  = p_trkorr
    TABLES
      wt_e071                    = lt_objs
      wt_e071k                   = lt_keys
    EXCEPTIONS
      key_char_in_non_char_field = 1
      key_check_keysyntax_error  = 2
      key_inttab_table           = 3
      key_longer_field_but_no_generc = 4
      key_missing_key_master_fields  = 5
      key_missing_key_tablekey   = 6
      key_non_char_but_no_generic = 7
      key_no_key_fields          = 8
      key_string_longer_char_key = 9
      key_table_has_no_fields    = 10
      key_table_not_activ        = 11
      key_unallowed_key_function = 12
      key_unallowed_key_object   = 13
      key_unallowed_key_objname  = 14
      key_unallowed_key_pgmid    = 15
      key_without_header         = 16
      ob_check_obj_error         = 17
      ob_devclass_no_exist       = 18
      ob_empty_key               = 19
      ob_generic_objectname      = 20
      ob_ill_delivery_transport  = 21
      ob_ill_lock                = 22
      ob_ill_parts_transport     = 23
      ob_ill_source_system       = 24
      ob_ill_system_object       = 25
      ob_ill_target              = 26
      ob_inttab_table            = 27
      ob_local_object            = 28
      ob_locked_by_other         = 29
      ob_modif_only_in_modif_order = 30
      ob_name_too_long           = 31
      ob_no_append_of_corr_entry = 32
      ob_no_append_of_c_member   = 33
      ob_no_consolidation_transport = 34
      ob_no_original             = 35
      ob_no_shared_repairs       = 36
      ob_no_systemname           = 37
      ob_no_systemtype           = 38
      ob_no_tadir                = 39
      ob_no_tadir_not_lockable   = 40
      ob_privat_object           = 41
      ob_repair_only_in_repair_order = 42
      ob_resered_name            = 43
      ob_syntaxerror             = 44
      ob_table_has_no_fields     = 45
      ob_table_not_activ         = 46
      tr_enqueue_failed          = 47
      tr_errors_in_error_table   = 48
      tr_ill_korrnum             = 49
      tr_lockmod_failed          = 50
      tr_lock_enqueue_failed     = 51
      tr_not_owner               = 52
      tr_no_systemname           = 53
      tr_no_systemtype           = 54
      tr_order_not_exist         = 55
      tr_order_released          = 56
      tr_order_update_failed     = 57
      tr_wrong_order_type        = 58
      tr_wrong_order_type_hdr    = 59
      OTHERS                     = 60.
  IF sy-subrc <> 0.
    MESSAGE |Could not add objects to { p_trkorr } (RC { sy-subrc })| TYPE 'S' DISPLAY LIKE 'E'.
    RETURN.
  ENDIF.

  DESCRIBE TABLE lt_objs LINES lv_cnt.
  MESSAGE |{ lv_cnt } object(s) added to { p_trkorr }| TYPE 'S'.
ENDFORM.
