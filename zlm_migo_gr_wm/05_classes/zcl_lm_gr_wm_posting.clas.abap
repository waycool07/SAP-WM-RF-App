"! Replaces lf_post_gds_rcpt_9004 / gf_wrapper_migo_create (BAPI_GOODSMVT_CREATE, GM code 01, mvt 101)
"! Posts through the released RAP BO I_MaterialDocumentTP. The material document number is late-numbered:
"! it is only known in the save phase, see the saver in ZBP_R_LM_GRWM_HDR.
"! VERIFY IN ADT against the target release: item field names and the _SerialNumber composition.
CLASS zcl_lm_gr_wm_posting DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES: BEGIN OF ty_item,
             item_uuid  TYPE sysuuid_x16,
             doc_item   TYPE ebelp,
             deliv_item TYPE posnr,
             material   TYPE matnr,
             plant      TYPE werks_d,
             stor_loc   TYPE lgort_d,
             batch      TYPE charg_d,
             stock_type TYPE insmk,
             uom        TYPE meins,
             entry_qty  TYPE menge_d,
           END OF ty_item,
           tt_item TYPE STANDARD TABLE OF ty_item WITH EMPTY KEY,
           BEGIN OF ty_serial,
             item_uuid TYPE sysuuid_x16,
             serial_no TYPE gernr,
           END OF ty_serial,
           tt_serial TYPE STANDARD TABLE OF ty_serial WITH EMPTY KEY,
           BEGIN OF ty_pending,
             gr_uuid TYPE sysuuid_x16,
             pid     TYPE abp_behv_pid,
           END OF ty_pending.

    "! Buffer read by the saver to resolve the late-numbered material document
    CLASS-DATA gt_pending TYPE STANDARD TABLE OF ty_pending WITH EMPTY KEY.

    CLASS-METHODS post
      IMPORTING iv_gr_uuid  TYPE sysuuid_x16
                iv_doc_type TYPE c
                iv_docno    TYPE ebeln
                iv_xblnr    TYPE xblnr
                it_items    TYPE tt_item
                it_serials  TYPE tt_serial
      RETURNING VALUE(rt_msg) TYPE zcx_lm_gr_wm=>tt_msg.

  PRIVATE SECTION.
    CLASS-METHODS stock_type_to_gm
      IMPORTING iv_insmk TYPE insmk RETURNING VALUE(rv_type) TYPE c.
ENDCLASS.

CLASS zcl_lm_gr_wm_posting IMPLEMENTATION.

  METHOD stock_type_to_gm.
    rv_type = SWITCH #( iv_insmk WHEN 'X' THEN '02'     " quality inspection
                                 WHEN 'S' THEN '03'     " blocked
                                 ELSE '01' ).           " unrestricted
  ENDMETHOD.

  METHOD post.
    DATA lt_create_items TYPE TABLE FOR CREATE i_materialdocumenttp\_materialdocumentitem.

    " Delivery receipt: the STO is the PO reference, the delivery is carried on the item
    DATA(lv_po) = iv_docno.
    IF iv_doc_type = zcl_lm_gr_wm_document=>gc_type_delivery.
      SELECT SINGLE vgbel FROM lips WHERE vbeln = @iv_docno INTO @lv_po.
    ENDIF.

    APPEND INITIAL LINE TO lt_create_items ASSIGNING FIELD-SYMBOL(<ls_create>).
    <ls_create>-%cid_ref = 'H1'.
    LOOP AT it_items INTO DATA(ls_item).
      DATA(lv_cid) = |I{ sy-tabix }|.
      APPEND VALUE #(
        %cid                     = lv_cid
        plant                    = ls_item-plant
        storagelocation          = ls_item-stor_loc
        material                 = ls_item-material
        batch                    = ls_item-batch
        goodsmovementtype        = '101'
        inventorystocktype       = stock_type_to_gm( ls_item-stock_type )
        goodsmovementrefdoctype  = 'B'                       " mvt_ind B = against PO
        purchaseorder            = lv_po
        purchaseorderitem        = ls_item-doc_item
        deliverydocument         = COND #( WHEN iv_doc_type = zcl_lm_gr_wm_document=>gc_type_delivery THEN iv_docno )
        deliverydocumentitem     = COND #( WHEN iv_doc_type = zcl_lm_gr_wm_document=>gc_type_delivery THEN ls_item-deliv_item )
        quantityinentryunit      = ls_item-entry_qty
        entryunit                = ls_item-uom
        %control = VALUE #(
          plant = if_abap_behv=>mk-on storagelocation = if_abap_behv=>mk-on
          material = if_abap_behv=>mk-on batch = COND #( WHEN ls_item-batch IS NOT INITIAL THEN if_abap_behv=>mk-on )
          goodsmovementtype = if_abap_behv=>mk-on inventorystocktype = if_abap_behv=>mk-on
          goodsmovementrefdoctype = if_abap_behv=>mk-on
          purchaseorder = if_abap_behv=>mk-on purchaseorderitem = if_abap_behv=>mk-on
          deliverydocument = COND #( WHEN iv_doc_type = zcl_lm_gr_wm_document=>gc_type_delivery THEN if_abap_behv=>mk-on )
          deliverydocumentitem = COND #( WHEN iv_doc_type = zcl_lm_gr_wm_document=>gc_type_delivery THEN if_abap_behv=>mk-on )
          quantityinentryunit = if_abap_behv=>mk-on entryunit = if_abap_behv=>mk-on ) ) TO <ls_create>-%target.
    ENDLOOP.

    MODIFY ENTITIES OF i_materialdocumenttp
      ENTITY materialdocument
        CREATE FROM VALUE #( ( %cid              = 'H1'
                               goodsmovementcode = '01'                    " GR
                               postingdate       = cl_abap_context_info=>get_system_date( )
                               documentdate      = cl_abap_context_info=>get_system_date( )
                               referencedocument = COND #( WHEN iv_doc_type = zcl_lm_gr_wm_document=>gc_type_delivery
                                                           THEN iv_docno ELSE iv_xblnr )
                               %control = VALUE #( goodsmovementcode = if_abap_behv=>mk-on
                                                   postingdate = if_abap_behv=>mk-on
                                                   documentdate = if_abap_behv=>mk-on
                                                   referencedocument = if_abap_behv=>mk-on ) ) )
      ENTITY materialdocument
        CREATE BY \_materialdocumentitem
        FROM lt_create_items
      MAPPED   DATA(ls_mapped)
      FAILED   DATA(ls_failed)
      REPORTED DATA(ls_reported).

    " --- Serial numbers: one entry per serial, linked to its item via the item cid.
    " Needs the _SerialNumber composition of the item entity. VERIFY in ADT (release dependent).
    " LOOP AT it_serials INTO DATA(ls_ser). ... MODIFY ENTITIES ... CREATE BY \_serialnumber ... ENDLOOP.

    IF ls_failed-materialdocument IS NOT INITIAL OR ls_failed-materialdocumentitem IS NOT INITIAL.
      LOOP AT ls_reported-materialdocument INTO DATA(ls_rep) WHERE %msg IS BOUND.
        APPEND zcx_lm_gr_wm=>mk( iv_number = 020 iv_text = ls_rep-%msg->if_message~get_text( ) ) TO rt_msg.
      ENDLOOP.
      LOOP AT ls_reported-materialdocumentitem INTO DATA(ls_rep_i) WHERE %msg IS BOUND.
        APPEND zcx_lm_gr_wm=>mk( iv_number = 020 iv_text = ls_rep_i-%msg->if_message~get_text( ) ) TO rt_msg.
      ENDLOOP.
      IF rt_msg IS INITIAL.
        APPEND zcx_lm_gr_wm=>mk( iv_number = 020 ) TO rt_msg.
      ENDIF.
      RETURN.
    ENDIF.

    APPEND VALUE #( gr_uuid = iv_gr_uuid pid = ls_mapped-materialdocument[ 1 ]-%pid ) TO gt_pending.
  ENDMETHOD.
ENDCLASS.
