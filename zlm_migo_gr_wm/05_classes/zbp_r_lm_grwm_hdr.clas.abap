"======================================================================
" Global class ZBP_R_LM_GRWM_HDR (behavior pool): main source
"======================================================================
CLASS zbp_r_lm_grwm_hdr DEFINITION PUBLIC ABSTRACT FINAL FOR BEHAVIOR OF zr_lm_grwm_hdr.
ENDCLASS.

CLASS zbp_r_lm_grwm_hdr IMPLEMENTATION.
ENDCLASS.

"======================================================================
" Local types / implementations include (CCIMP)
"======================================================================

*---------------------------------------------------------------------*
* RECEIPT (header): 9001 + 9004 + putaway hand-off
*---------------------------------------------------------------------*
CLASS lhc_receipt DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    METHODS get_instance_features FOR INSTANCE FEATURES
      IMPORTING keys REQUEST requested_features FOR Receipt RESULT result.
    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      IMPORTING REQUEST requested_authorizations FOR Receipt RESULT result.
    METHODS get_instance_authorizations FOR INSTANCE AUTHORIZATION
      IMPORTING keys REQUEST requested_authorizations FOR Receipt RESULT result.

    METHODS setuserdefaults FOR DETERMINE ON MODIFY IMPORTING keys FOR Receipt~SetUserDefaults.
    METHODS validatedocnumber FOR VALIDATE ON SAVE IMPORTING keys FOR Receipt~ValidateDocNumber.

    METHODS loaddocument FOR MODIFY IMPORTING keys FOR ACTION Receipt~LoadDocument RESULT result.
    METHODS post         FOR MODIFY IMPORTING keys FOR ACTION Receipt~Post         RESULT result.
    METHODS startputaway FOR MODIFY IMPORTING keys FOR ACTION Receipt~StartPutaway RESULT result.

    METHODS to_msg IMPORTING is_msg TYPE zcx_lm_gr_wm=>ty_msg
                   RETURNING VALUE(ro_msg) TYPE REF TO if_abap_behv_message.
ENDCLASS.

CLASS lhc_receipt IMPLEMENTATION.

  METHOD to_msg.
    IF is_msg-text IS NOT INITIAL.
      ro_msg = new_message_with_text( severity = is_msg-severity text = is_msg-text ).
    ELSE.
      ro_msg = new_message( id = 'ZLM_GR_WM' number = is_msg-number severity = is_msg-severity
                            v1 = is_msg-v1 v2 = is_msg-v2 v3 = is_msg-v3 v4 = is_msg-v4 ).
    ENDIF.
  ENDMETHOD.

  METHOD get_instance_features.
    READ ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
      ENTITY Receipt FIELDS ( Status DocNumber DocType ) WITH CORRESPONDING #( keys )
      RESULT DATA(lt_hdr).

    result = VALUE #( FOR h IN lt_hdr
      LET posted = xsdbool( h-Status = 'P' )
          draft  = xsdbool( h-%is_draft = if_abap_behv=>mk-on ) IN
      ( %tky    = h-%tky
        " DocNumber is typed once; after items are loaded (DocType set) or posted it is locked
        %field-DocNumber = COND #( WHEN posted = abap_true OR h-DocType IS NOT INITIAL
                                   THEN if_abap_behv=>fc-f-read_only ELSE if_abap_behv=>fc-f-unrestricted )
        %update = COND #( WHEN posted = abap_true THEN if_abap_behv=>fc-o-disabled ELSE if_abap_behv=>fc-o-enabled )
        %delete = COND #( WHEN posted = abap_true THEN if_abap_behv=>fc-o-disabled ELSE if_abap_behv=>fc-o-enabled )
        %action-LoadDocument = COND #( WHEN posted = abap_false AND h-DocNumber IS NOT INITIAL
                                       THEN if_abap_behv=>fc-o-enabled ELSE if_abap_behv=>fc-o-disabled )
        " Post runs on the saved (active) receipt: user saves the draft first
        %action-Post         = COND #( WHEN posted = abap_false AND draft = abap_false AND h-DocNumber IS NOT INITIAL
                                       THEN if_abap_behv=>fc-o-enabled ELSE if_abap_behv=>fc-o-disabled )
        %action-StartPutaway = COND #( WHEN posted = abap_true AND draft = abap_false
                                       THEN if_abap_behv=>fc-o-enabled ELSE if_abap_behv=>fc-o-disabled ) ) ).
  ENDMETHOD.

  METHOD get_global_authorizations.
    " Any RF receipt user may create; real checks are on plant and movement type in the instance method
    IF requested_authorizations-%create = if_abap_behv=>mk-on.
      result-%create = if_abap_behv=>auth-allowed.
    ENDIF.
  ENDMETHOD.

  METHOD get_instance_authorizations.
    " The old transaction only did AUTHORITY_CHECK_TCODE. Object level checks added here.
    READ ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
      ENTITY Receipt FIELDS ( Plant ) WITH CORRESPONDING #( keys ) RESULT DATA(lt_hdr).

    LOOP AT lt_hdr INTO DATA(ls_hdr).
      DATA(lv_ok) = abap_true.
      AUTHORITY-CHECK OBJECT 'M_MSEG_WWE' ID 'ACTVT' FIELD '01' ID 'WERKS' FIELD ls_hdr-Plant.
      IF sy-subrc <> 0. lv_ok = abap_false. ENDIF.
      AUTHORITY-CHECK OBJECT 'M_MSEG_BWE' ID 'ACTVT' FIELD '01' ID 'BWART' FIELD '101'.
      IF sy-subrc <> 0. lv_ok = abap_false. ENDIF.

      DATA(lv_auth) = COND #( WHEN lv_ok = abap_true THEN if_abap_behv=>auth-allowed ELSE if_abap_behv=>auth-unauthorized ).
      APPEND VALUE #( %tky = ls_hdr-%tky
                      %update              = lv_auth
                      %delete              = lv_auth
                      %action-LoadDocument = lv_auth
                      %action-Post         = lv_auth
                      %action-StartPutaway = lv_auth ) TO result.
    ENDLOOP.
  ENDMETHOD.

  METHOD setuserdefaults.
    TRY.
        DATA(ls_def) = zcl_lm_gr_wm_context=>get_defaults( ).
      CATCH zcx_lm_gr_wm INTO DATA(lx).
        LOOP AT keys INTO DATA(ls_key).
          APPEND VALUE #( %tky = ls_key-%tky ) TO failed-receipt.
          APPEND VALUE #( %tky = ls_key-%tky %msg = to_msg( lx->ms_msg ) ) TO reported-receipt.
        ENDLOOP.
        RETURN.
    ENDTRY.

    MODIFY ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
      ENTITY Receipt UPDATE FIELDS ( Plant Warehouse UserStorageLocation Status )
      WITH VALUE #( FOR k IN keys ( %tky = k-%tky Plant = ls_def-plant Warehouse = ls_def-whse
                                    UserStorageLocation = ls_def-sloc Status = 'N' ) ).
  ENDMETHOD.

  METHOD validatedocnumber.
    READ ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
      ENTITY Receipt FIELDS ( DocNumber ) WITH CORRESPONDING #( keys ) RESULT DATA(lt_hdr).
    LOOP AT lt_hdr INTO DATA(ls_hdr) WHERE DocNumber IS INITIAL.
      APPEND VALUE #( %tky = ls_hdr-%tky ) TO failed-receipt.
      APPEND VALUE #( %tky = ls_hdr-%tky %element-DocNumber = if_abap_behv=>mk-on
                      %msg = to_msg( zcx_lm_gr_wm=>mk( iv_number = 001 ) ) ) TO reported-receipt.
    ENDLOOP.
  ENDMETHOD.

  METHOD loaddocument.
    " 9001 ENTER. Reads the document, rebuilds the item list (replaces PO item list 9002).
    READ ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
      ENTITY Receipt ALL FIELDS WITH CORRESPONDING #( keys ) RESULT DATA(lt_hdr)
      ENTITY Receipt BY \_Item FIELDS ( ItemUuid ) WITH CORRESPONDING #( keys ) RESULT DATA(lt_old).

    LOOP AT lt_hdr INTO DATA(ls_hdr).
      TRY.
          zcl_lm_gr_wm_document=>load(
            EXPORTING iv_docno = ls_hdr-DocNumber iv_plant = ls_hdr-Plant iv_sloc = ls_hdr-UserStorageLocation
            IMPORTING ev_doc_type = DATA(lv_type) et_items = DATA(lt_items) ).
        CATCH zcx_lm_gr_wm INTO DATA(lx).
          APPEND VALUE #( %tky = ls_hdr-%tky ) TO failed-receipt.
          APPEND VALUE #( %tky = ls_hdr-%tky %msg = to_msg( lx->ms_msg ) ) TO reported-receipt.
          CONTINUE.
      ENDTRY.

      " Drop any previously loaded lines (document changed), then create the new ones
      MODIFY ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
        ENTITY Item DELETE FROM VALUE #( FOR o IN lt_old WHERE ( GrUuid = ls_hdr-GrUuid ) ( %tky = o-%tky ) ).

      MODIFY ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
        ENTITY Receipt UPDATE FIELDS ( DocType )
          WITH VALUE #( ( %tky = ls_hdr-%tky DocType = lv_type ) )
        ENTITY Receipt CREATE BY \_Item
          FIELDS ( DocItem DeliveryItem Material MaterialText Plant StorageLocation StorageLocationText
                   FixedBin Batch ValuationType StockType Uom OrderQty OpenQty MaxQty EntryQty Unlimited
                   OverDeliveryTolerance SerialProfile Requisitioner AccountAssignment )
          WITH VALUE #( ( %tky = ls_hdr-%tky
                          %target = VALUE #( FOR i IN lt_items INDEX INTO n
                            ( %cid = |ITM{ n }| %is_draft = ls_hdr-%is_draft
                              DocItem = i-doc_item DeliveryItem = i-deliv_item Material = i-material
                              MaterialText = i-material_text Plant = i-plant StorageLocation = i-stor_loc
                              StorageLocationText = i-stor_loc_text FixedBin = i-fixed_bin Batch = i-batch
                              ValuationType = i-val_type StockType = i-stock_type Uom = i-uom
                              OrderQty = i-order_qty OpenQty = i-open_qty MaxQty = i-max_qty
                              EntryQty = i-entry_qty Unlimited = i-unlimited
                              OverDeliveryTolerance = i-over_del_tol SerialProfile = i-serial_profile
                              Requisitioner = i-requisitioner AccountAssignment = i-acct_assignment ) ) ) )
        REPORTED DATA(lt_rep_create).
    ENDLOOP.

    READ ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
      ENTITY Receipt ALL FIELDS WITH CORRESPONDING #( keys ) RESULT DATA(lt_result).
    result = VALUE #( FOR r IN lt_result ( %tky = r-%tky %param = r ) ).
  ENDMETHOD.

  METHOD post.
    " 9004 F1 Post: one call for all items with a quantity, like BAPI_GOODSMVT_CREATE
    READ ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
      ENTITY Receipt ALL FIELDS WITH CORRESPONDING #( keys ) RESULT DATA(lt_hdr)
      ENTITY Receipt BY \_Item ALL FIELDS WITH CORRESPONDING #( keys ) RESULT DATA(lt_itm).
    READ ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
      ENTITY Item BY \_Serial ALL FIELDS WITH CORRESPONDING #( lt_itm ) RESULT DATA(lt_ser).

    LOOP AT lt_hdr INTO DATA(ls_hdr).
      DATA(lt_msg) = VALUE zcx_lm_gr_wm=>tt_msg( ).

      IF ls_hdr-Status = 'P'.
        APPEND zcx_lm_gr_wm=>mk( iv_number = 019 iv_v1 = ls_hdr-MaterialDocument ) TO lt_msg.
      ENDIF.

      DATA(lt_post) = VALUE zcl_lm_gr_wm_posting=>tt_item( ).
      LOOP AT lt_itm INTO DATA(ls_itm) WHERE GrUuid = ls_hdr-GrUuid AND EntryQty > 0.
        APPEND VALUE #( item_uuid = ls_itm-ItemUuid doc_item = ls_itm-DocItem deliv_item = ls_itm-DeliveryItem
                        material = ls_itm-Material plant = ls_itm-Plant stor_loc = ls_itm-StorageLocation
                        batch = ls_itm-Batch stock_type = ls_itm-StockType uom = ls_itm-Uom
                        entry_qty = ls_itm-EntryQty ) TO lt_post.
      ENDLOOP.
      IF lt_post IS INITIAL.
        APPEND zcx_lm_gr_wm=>mk( iv_number = 018 ) TO lt_msg.
      ENDIF.

      IF lt_msg IS INITIAL.
        lt_msg = zcl_lm_gr_wm_posting=>post(
          iv_gr_uuid  = ls_hdr-GrUuid
          iv_doc_type = ls_hdr-DocType
          iv_docno    = ls_hdr-DocNumber
          iv_xblnr    = ls_hdr-DeliveryNote
          it_items    = lt_post
          it_serials  = VALUE #( FOR s IN lt_ser ( item_uuid = s-ItemUuid serial_no = s-SerialNo ) ) ).
      ENDIF.

      IF lt_msg IS NOT INITIAL.
        APPEND VALUE #( %tky = ls_hdr-%tky ) TO failed-receipt.
        LOOP AT lt_msg INTO DATA(ls_msg).
          APPEND VALUE #( %tky = ls_hdr-%tky %action-Post = if_abap_behv=>mk-on
                          %msg = to_msg( ls_msg ) ) TO reported-receipt.
        ENDLOOP.
        CONTINUE.
      ENDIF.

      " Marks the BO as changed so the saver runs; the saver then adds the material document number
      MODIFY ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
        ENTITY Receipt UPDATE FIELDS ( Status ) WITH VALUE #( ( %tky = ls_hdr-%tky Status = 'P' ) ).
      APPEND VALUE #( %tky = ls_hdr-%tky
                      %msg = to_msg( zcx_lm_gr_wm=>mk( iv_number = 021
                                       iv_severity = if_abap_behv_message=>severity-success ) ) ) TO reported-receipt.
    ENDLOOP.

    READ ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
      ENTITY Receipt ALL FIELDS WITH CORRESPONDING #( keys ) RESULT DATA(lt_result).
    result = VALUE #( FOR r IN lt_result ( %tky = r-%tky %param = r ) ).
  ENDMETHOD.

  METHOD startputaway.
    " "Immediate putaway? Yes". Runs after the post is committed, so the TR now exists on MSEG.
    READ ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
      ENTITY Receipt ALL FIELDS WITH CORRESPONDING #( keys ) RESULT DATA(lt_hdr).

    LOOP AT lt_hdr INTO DATA(ls_hdr).
      TRY.
          zcl_lm_gr_wm_putaway=>get_transfer_requirement(
            EXPORTING iv_mblnr = ls_hdr-MaterialDocument iv_mjahr = ls_hdr-MaterialDocumentYear
            IMPORTING es_tr = DATA(ls_tr) ).
        CATCH zcx_lm_gr_wm INTO DATA(lx).
          APPEND VALUE #( %tky = ls_hdr-%tky ) TO failed-receipt.
          APPEND VALUE #( %tky = ls_hdr-%tky %msg = to_msg( lx->ms_msg ) ) TO reported-receipt.
          CONTINUE.
      ENDTRY.
      MODIFY ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
        ENTITY Receipt UPDATE FIELDS ( PutawayTrNumber Warehouse )
        WITH VALUE #( ( %tky = ls_hdr-%tky PutawayTrNumber = ls_tr-tbnum Warehouse = ls_tr-lgnum ) ).
    ENDLOOP.

    READ ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
      ENTITY Receipt ALL FIELDS WITH CORRESPONDING #( keys ) RESULT DATA(lt_result).
    result = VALUE #( FOR r IN lt_result ( %tky = r-%tky %param = r ) ).
  ENDMETHOD.
ENDCLASS.

*---------------------------------------------------------------------*
* ITEM: 9002 / 9003 / 9005 checks
*---------------------------------------------------------------------*
CLASS lhc_item DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    METHODS get_instance_features FOR INSTANCE FEATURES
      IMPORTING keys REQUEST requested_features FOR Item RESULT result.
    METHODS derivestoragelocationdata FOR DETERMINE ON MODIFY IMPORTING keys FOR Item~DeriveStorageLocationData.
    METHODS validatestoragelocation FOR VALIDATE ON SAVE IMPORTING keys FOR Item~ValidateStorageLocation.
    METHODS validatequantity FOR VALIDATE ON SAVE IMPORTING keys FOR Item~ValidateQuantity.
    METHODS validateserials FOR VALIDATE ON SAVE IMPORTING keys FOR Item~ValidateSerials.

    METHODS to_msg IMPORTING is_msg TYPE zcx_lm_gr_wm=>ty_msg
                   RETURNING VALUE(ro_msg) TYPE REF TO if_abap_behv_message.
ENDCLASS.

CLASS lhc_item IMPLEMENTATION.

  METHOD to_msg.
    IF is_msg-text IS NOT INITIAL.
      ro_msg = new_message_with_text( severity = is_msg-severity text = is_msg-text ).
    ELSE.
      ro_msg = new_message( id = 'ZLM_GR_WM' number = is_msg-number severity = is_msg-severity
                            v1 = is_msg-v1 v2 = is_msg-v2 v3 = is_msg-v3 v4 = is_msg-v4 ).
    ENDIF.
  ENDMETHOD.

  METHOD get_instance_features.
    " Delivery receipts: the quantity is fixed (9003 has no qty entry for deliveries)
    READ ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
      ENTITY Item BY \_Receipt FIELDS ( DocType Status ) WITH CORRESPONDING #( keys )
      RESULT DATA(lt_hdr) LINK DATA(lt_link).

    LOOP AT keys INTO DATA(ls_key).
      DATA(ls_h) = VALUE #( lt_hdr[ %tky = lt_link[ source-%tky = ls_key-%tky ]-target-%tky ] OPTIONAL ).
      APPEND VALUE #(
        %tky            = ls_key-%tky
        %update         = COND #( WHEN ls_h-Status = 'P' THEN if_abap_behv=>fc-o-disabled ELSE if_abap_behv=>fc-o-enabled )
        %field-EntryQty = COND #( WHEN ls_h-DocType = 'D' OR ls_h-Status = 'P'
                                  THEN if_abap_behv=>fc-f-read_only ELSE if_abap_behv=>fc-f-unrestricted ) ) TO result.
    ENDLOOP.
  ENDMETHOD.

  METHOD derivestoragelocationdata.
    READ ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
      ENTITY Item FIELDS ( Plant Material StorageLocation ) WITH CORRESPONDING #( keys ) RESULT DATA(lt_itm).

    LOOP AT lt_itm INTO DATA(ls_itm).
      zcl_lm_gr_wm_document=>get_sloc_data( EXPORTING iv_plant = ls_itm-Plant iv_material = ls_itm-Material
                                                      iv_sloc = ls_itm-StorageLocation
                                            IMPORTING ev_text = DATA(lv_text) ev_bin = DATA(lv_bin) ).
      MODIFY ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
        ENTITY Item UPDATE FIELDS ( StorageLocationText FixedBin )
        WITH VALUE #( ( %tky = ls_itm-%tky StorageLocationText = lv_text FixedBin = lv_bin ) ).
    ENDLOOP.
  ENDMETHOD.

  METHOD validatestoragelocation.
    READ ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
      ENTITY Item FIELDS ( Plant Material StorageLocation ) WITH CORRESPONDING #( keys ) RESULT DATA(lt_itm)
      ENTITY Item BY \_Receipt FIELDS ( Warehouse ) WITH CORRESPONDING #( keys ) RESULT DATA(lt_hdr) LINK DATA(lt_link).

    LOOP AT lt_itm INTO DATA(ls_itm).
      DATA(lv_whse) = VALUE #( lt_hdr[ %tky = lt_link[ source-%tky = ls_itm-%tky ]-target-%tky ]-Warehouse OPTIONAL ).
      DATA(lt_msg) = zcl_lm_gr_wm_checks=>check_sloc( iv_plant = ls_itm-Plant iv_sloc = ls_itm-StorageLocation
                                                      iv_material = ls_itm-Material iv_whse = lv_whse ).
      LOOP AT lt_msg INTO DATA(ls_msg).
        APPEND VALUE #( %tky = ls_itm-%tky ) TO failed-item.
        APPEND VALUE #( %tky = ls_itm-%tky %element-StorageLocation = if_abap_behv=>mk-on
                        %msg = to_msg( ls_msg ) ) TO reported-item.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.

  METHOD validatequantity.
    READ ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
      ENTITY Item ALL FIELDS WITH CORRESPONDING #( keys ) RESULT DATA(lt_itm)
      ENTITY Item BY \_Receipt FIELDS ( DocType ) WITH CORRESPONDING #( keys ) RESULT DATA(lt_hdr) LINK DATA(lt_link).

    LOOP AT lt_itm INTO DATA(ls_itm).
      DATA(lv_type) = VALUE #( lt_hdr[ %tky = lt_link[ source-%tky = ls_itm-%tky ]-target-%tky ]-DocType OPTIONAL ).
      DATA(lt_msg) = zcl_lm_gr_wm_checks=>check_qty( VALUE #(
        doc_type = lv_type uom = ls_itm-Uom entry_qty = ls_itm-EntryQty order_qty = ls_itm-OrderQty
        open_qty = ls_itm-OpenQty max_qty = ls_itm-MaxQty unlimited = ls_itm-Unlimited
        over_del_tol = ls_itm-OverDeliveryTolerance serial_profile = ls_itm-SerialProfile ) ).
      LOOP AT lt_msg INTO DATA(ls_msg).
        IF ls_msg-severity = if_abap_behv_message=>severity-error.     " warnings do not block, they inform
          APPEND VALUE #( %tky = ls_itm-%tky ) TO failed-item.
        ENDIF.
        APPEND VALUE #( %tky = ls_itm-%tky %element-EntryQty = if_abap_behv=>mk-on
                        %msg = to_msg( ls_msg ) ) TO reported-item.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.

  METHOD validateserials.
    READ ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
      ENTITY Item FIELDS ( SerialProfile EntryQty ) WITH CORRESPONDING #( keys ) RESULT DATA(lt_itm)
      ENTITY Item BY \_Serial FIELDS ( SerUuid ) WITH CORRESPONDING #( keys ) RESULT DATA(lt_ser) LINK DATA(lt_link).

    LOOP AT lt_itm INTO DATA(ls_itm).
      DATA(lv_count) = REDUCE i( INIT n = 0 FOR l IN lt_link WHERE ( source-%tky = ls_itm-%tky ) NEXT n = n + 1 ).
      DATA(lt_msg) = zcl_lm_gr_wm_checks=>check_serials( iv_serial_profile = ls_itm-SerialProfile
                                                         iv_entry_qty = ls_itm-EntryQty iv_count = lv_count ).
      LOOP AT lt_msg INTO DATA(ls_msg).
        APPEND VALUE #( %tky = ls_itm-%tky ) TO failed-item.
        APPEND VALUE #( %tky = ls_itm-%tky %element-EntryQty = if_abap_behv=>mk-on
                        %msg = to_msg( ls_msg ) ) TO reported-item.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.
ENDCLASS.

*---------------------------------------------------------------------*
* SERIAL: keys only (serial capture popup replaced by child table)
*---------------------------------------------------------------------*
CLASS lhc_serial DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    METHODS setkeys FOR DETERMINE ON MODIFY IMPORTING keys FOR Serial~SetKeys.
ENDCLASS.

CLASS lhc_serial IMPLEMENTATION.
  METHOD setkeys.
    READ ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
      ENTITY Serial FIELDS ( ItemUuid ) WITH CORRESPONDING #( keys ) RESULT DATA(lt_ser)
      ENTITY Serial BY \_Item FIELDS ( GrUuid ) WITH CORRESPONDING #( keys ) RESULT DATA(lt_itm) LINK DATA(lt_link).
    MODIFY ENTITIES OF zr_lm_grwm_hdr IN LOCAL MODE
      ENTITY Serial UPDATE FIELDS ( GrUuid )
      WITH VALUE #( FOR s IN lt_ser
                    ( %tky = s-%tky
                      GrUuid = VALUE #( lt_itm[ %tky = lt_link[ source-%tky = s-%tky ]-target-%tky ]-GrUuid OPTIONAL ) ) ).
  ENDMETHOD.
ENDCLASS.

*---------------------------------------------------------------------*
* SAVER: resolves the late-numbered material document (additional save)
*---------------------------------------------------------------------*
CLASS lsc_zr_lm_grwm_hdr DEFINITION INHERITING FROM cl_abap_behavior_saver.
  PROTECTED SECTION.
    METHODS save_modified REDEFINITION.
    METHODS cleanup_finalize REDEFINITION.
ENDCLASS.

CLASS lsc_zr_lm_grwm_hdr IMPLEMENTATION.
  METHOD save_modified.
    LOOP AT zcl_lm_gr_wm_posting=>gt_pending INTO DATA(ls_pending).
      CONVERT KEY OF i_materialdocumenttp FROM ls_pending-pid TO FINAL(ls_key).
      UPDATE zlm_grwm_hdr
        SET mat_doc      = @ls_key-materialdocument,
            mat_doc_year = @ls_key-materialdocumentyear,
            status       = 'P'
        WHERE gr_uuid = @ls_pending-gr_uuid.
    ENDLOOP.
    CLEAR zcl_lm_gr_wm_posting=>gt_pending.
  ENDMETHOD.

  METHOD cleanup_finalize.
    CLEAR zcl_lm_gr_wm_posting=>gt_pending.
  ENDMETHOD.
ENDCLASS.
