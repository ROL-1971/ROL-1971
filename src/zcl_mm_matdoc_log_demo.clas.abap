"! <p class="shorttext synchronized">Example: log MODIFY / COMMIT ENTITIES of I_MaterialDocumentTP</p>
"! ABAP Cloud replacement of the former report ZMM_MATDOC_LOG_USAGE.
"! Run with F9 in ADT (console application); output goes to the ADT console.
CLASS zcl_mm_matdoc_log_demo DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

    "! Posts the material document and logs REPORTED / FAILED
    "! @parameter it_header | Header data for CREATE
    "! @parameter it_item   | Item data for CREATE BY \_MaterialDocumentItem
    "! @parameter iv_rsnum  | Reservation number, used as external ID of the log
    METHODS post
      IMPORTING it_header TYPE TABLE FOR CREATE i_materialdocumenttp\\materialdocument
                it_item   TYPE TABLE FOR CREATE i_materialdocumenttp\\materialdocument\_materialdocumentitem
                iv_rsnum  TYPE string
      RETURNING VALUE(rt_messages) TYPE string_table.
ENDCLASS.


CLASS zcl_mm_matdoc_log_demo IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    " ... fill the header / item tables as before, then call post( ) ...
    out->write( `Fill it_header / it_item and call post( )` ).
  ENDMETHOD.


  METHOD post.
    DATA lo_log TYPE REF TO zcl_mm_matdoc_log.

    TRY.
        lo_log = zcl_mm_matdoc_log=>create( iv_external_id = CONV #( |Reservation { iv_rsnum }| ) ).
      CATCH cx_bali_runtime.
        " no log possible (log object not maintained) - continue without log
    ENDTRY.

    MODIFY ENTITIES OF i_materialdocumenttp
      ENTITY materialdocument
        CREATE FIELDS ( PostingDate DocumentDate GoodsMovementCode MaterialDocumentHeaderText
                        ManualPrintIsTriggered VersionForPrintingSlip )
        WITH it_header

      ENTITY materialdocument
        CREATE BY \_materialdocumentitem
        FIELDS ( GoodsMovementType Reservation ReservationItem EntryUnit QuantityInEntryUnit )
        WITH it_item
      MAPPED   FINAL(ls_mapped)
      FAILED   FINAL(ls_failed)
      REPORTED FINAL(ls_reported).

    IF lo_log IS BOUND.
      lo_log->add_reported( is_reported = ls_reported iv_step = 'MODIFY' ).
      lo_log->add_failed(   is_failed   = ls_failed   iv_step = 'MODIFY' ).
    ENDIF.

    IF ls_failed IS NOT INITIAL.
      ROLLBACK ENTITIES.
    ELSE.
      " most goods-movement errors (stock, period, ...) only come in the save phase
      COMMIT ENTITIES BEGIN
        RESPONSE OF i_materialdocumenttp
        FAILED   DATA(ls_commit_failed)
        REPORTED DATA(ls_commit_reported).

      IF lo_log IS BOUND.
        lo_log->add_reported( is_reported = ls_commit_reported iv_step = 'SAVE' ).
        lo_log->add_failed(   is_failed   = ls_commit_failed   iv_step = 'SAVE' ).
      ENDIF.

      IF ls_commit_failed IS INITIAL.
        " late numbering: get the final material document number
        LOOP AT ls_mapped-materialdocument ASSIGNING FIELD-SYMBOL(<ls_mapped>).
          CONVERT KEY OF i_materialdocumenttp
            FROM <ls_mapped>-%pid
            TO FINAL(ls_matdoc_key).
          DATA(lv_text) = |Material document { ls_matdoc_key-MaterialDocument }/{ ls_matdoc_key-MaterialDocumentYear } posted|.
          APPEND lv_text TO rt_messages.
          IF lo_log IS BOUND.
            lo_log->add_text( iv_severity = if_bali_constants=>c_severity_status
                              iv_text     = lv_text ).
          ENDIF.
        ENDLOOP.
      ENDIF.
      COMMIT ENTITIES END.
    ENDIF.

    IF lo_log IS BOUND.
      TRY.
          " saved via 2nd DB connection -> kept even after ROLLBACK ENTITIES
          lo_log->save( ).
        CATCH cx_bali_runtime INTO FINAL(lx_bali).
          " MESSAGE is not allowed in ABAP Cloud: return the text to the caller
          APPEND lx_bali->get_text( ) TO rt_messages.
      ENDTRY.
    ENDIF.
  ENDMETHOD.

ENDCLASS.
