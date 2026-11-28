"! Replaces PAI 9001 logic: lf_fill_poitems_9001, lf_get_qty_open_po_9001,
"! lf_chk_lfart_9001, lf_get_delivery_9001
CLASS zcl_lm_gr_wm_document DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES: BEGIN OF ty_item,
             doc_item        TYPE ebelp,
             deliv_item      TYPE posnr,
             material        TYPE matnr,
             material_text   TYPE maktx,
             plant           TYPE werks_d,
             stor_loc        TYPE lgort_d,
             stor_loc_text   TYPE lgobe,
             fixed_bin       TYPE lgpbe,
             batch           TYPE charg_d,
             val_type        TYPE bwtar_d,
             stock_type      TYPE insmk,
             uom             TYPE meins,
             order_qty       TYPE menge_d,
             open_qty        TYPE menge_d,
             max_qty         TYPE menge_d,
             entry_qty       TYPE menge_d,
             unlimited       TYPE xfeld,
             over_del_tol    TYPE uebto,
             serial_profile  TYPE serail,
             requisitioner   TYPE afnam,
             acct_assignment TYPE knttp,
           END OF ty_item,
           tt_item TYPE STANDARD TABLE OF ty_item WITH EMPTY KEY.

    CONSTANTS: gc_type_po       TYPE c LENGTH 1 VALUE 'P',
               gc_type_delivery TYPE c LENGTH 1 VALUE 'D'.

    "! 9001 ENTER: read the document and return the receivable items
    CLASS-METHODS load
      IMPORTING iv_docno    TYPE ebeln
                iv_plant    TYPE werks_d
                iv_sloc     TYPE lgort_d
      EXPORTING ev_doc_type TYPE c
                et_items    TYPE tt_item
      RAISING   zcx_lm_gr_wm.

    "! Fills texts, fixed bin and serial profile for one item (used on load and on SLoc change)
    CLASS-METHODS enrich_item CHANGING cs_item TYPE ty_item.

    CLASS-METHODS get_sloc_data
      IMPORTING iv_plant TYPE werks_d iv_material TYPE matnr iv_sloc TYPE lgort_d
      EXPORTING ev_text TYPE lgobe ev_bin TYPE lgpbe.

  PRIVATE SECTION.
    CLASS-METHODS load_po
      IMPORTING iv_docno TYPE ebeln iv_plant TYPE werks_d iv_sloc TYPE lgort_d
      EXPORTING et_items TYPE tt_item
      RAISING   zcx_lm_gr_wm.
    CLASS-METHODS load_delivery
      IMPORTING iv_docno TYPE ebeln iv_plant TYPE werks_d iv_sloc TYPE lgort_d
      EXPORTING et_items TYPE tt_item
      RAISING   zcx_lm_gr_wm.
    CLASS-METHODS raise_msg
      IMPORTING iv_number TYPE symsgno iv_v1 TYPE clike OPTIONAL iv_v2 TYPE clike OPTIONAL
      RAISING   zcx_lm_gr_wm.
ENDCLASS.

CLASS zcl_lm_gr_wm_document IMPLEMENTATION.

  METHOD raise_msg.
    RAISE EXCEPTION NEW zcx_lm_gr_wm( zcx_lm_gr_wm=>mk( iv_number = iv_number iv_v1 = iv_v1 iv_v2 = iv_v2 ) ).
  ENDMETHOD.

  METHOD load.
    DATA(lv_docno) = CONV ebeln( |{ iv_docno ALPHA = IN }| ).
    CLEAR: ev_doc_type, et_items.

    IF lv_docno IS INITIAL.
      raise_msg( iv_number = 001 iv_v1 = iv_docno ).
    ENDIF.

    SELECT SINGLE @abap_true FROM ekko WHERE ebeln = @lv_docno INTO @DATA(lv_is_po).
    IF lv_is_po = abap_true.
      ev_doc_type = gc_type_po.
      load_po( EXPORTING iv_docno = lv_docno iv_plant = iv_plant iv_sloc = iv_sloc
               IMPORTING et_items = et_items ).
    ELSE.
      ev_doc_type = gc_type_delivery.
      load_delivery( EXPORTING iv_docno = lv_docno iv_plant = iv_plant iv_sloc = iv_sloc
                     IMPORTING et_items = et_items ).
    ENDIF.

    LOOP AT et_items ASSIGNING FIELD-SYMBOL(<ls_item>).
      enrich_item( CHANGING cs_item = <ls_item> ).
    ENDLOOP.
  ENDMETHOD.

  METHOD load_po.
    SELECT SINGLE bstyp, loekz, frgrl FROM ekko WHERE ebeln = @iv_docno INTO @DATA(ls_ekko).

    IF ls_ekko-loekz IS NOT INITIAL.          " flagged for deletion
      raise_msg( iv_number = 002 iv_v1 = iv_docno ).
    ENDIF.
    IF ls_ekko-frgrl = abap_true.             " not yet released
      raise_msg( iv_number = 003 iv_v1 = iv_docno ).
    ENDIF.
    IF ls_ekko-bstyp <> 'F' AND ls_ekko-bstyp <> 'L'.
      raise_msg( iv_number = 004 iv_v1 = iv_docno ).
    ENDIF.

    SELECT ebelp, matnr, txz01, werks, lgort, bwtar, insmk, meins, menge,
           uebto, uebtk, afnam, knttp, elikz
      FROM ekpo
      WHERE ebeln = @iv_docno AND loekz = @space
      INTO TABLE @DATA(lt_ekpo).

    DELETE lt_ekpo WHERE elikz = abap_true AND uebtk = space.    " delivery complete
    IF lt_ekpo IS INITIAL.
      raise_msg( iv_number = 006 iv_v1 = iv_docno ).
    ENDIF.
    DELETE lt_ekpo WHERE werks <> iv_plant.
    IF lt_ekpo IS INITIAL.
      raise_msg( iv_number = 007 iv_v1 = iv_plant ).
    ENDIF.

    " Receipt history: GR (VGABE 1), debit minus credit
    SELECT ebelp, shkzg, SUM( menge ) AS qty
      FROM ekbe
      WHERE ebeln = @iv_docno AND vgabe = '1'
      GROUP BY ebelp, shkzg
      INTO TABLE @DATA(lt_hist).

    LOOP AT lt_ekpo INTO DATA(ls_ekpo).
      DATA(lv_delivered) = CONV menge_d( 0 ).
      LOOP AT lt_hist INTO DATA(ls_hist) WHERE ebelp = ls_ekpo-ebelp.
        IF ls_hist-shkzg = 'S'.
          lv_delivered += ls_hist-qty.
        ELSE.
          lv_delivered -= ls_hist-qty.
        ENDIF.
      ENDLOOP.

      DATA(lv_open) = COND menge_d( WHEN ls_ekpo-uebtk = abap_true THEN ls_ekpo-menge
                                    ELSE nmax( val1 = ls_ekpo-menge - lv_delivered val2 = 0 ) ).
      CHECK lv_open > 0.

      APPEND VALUE #(
        doc_item        = ls_ekpo-ebelp
        material        = ls_ekpo-matnr
        material_text   = ls_ekpo-txz01
        plant           = ls_ekpo-werks
        stor_loc        = COND #( WHEN ls_ekpo-lgort IS INITIAL AND ls_ekpo-matnr IS NOT INITIAL
                                  THEN iv_sloc ELSE ls_ekpo-lgort )     " ALM 867: blank SLoc -> user PID
        val_type        = ls_ekpo-bwtar
        stock_type      = ls_ekpo-insmk
        uom             = ls_ekpo-meins
        order_qty       = ls_ekpo-menge
        open_qty        = lv_open
        max_qty         = ls_ekpo-menge * ( 100 + ls_ekpo-uebto ) / 100
        entry_qty       = 0
        unlimited       = ls_ekpo-uebtk
        over_del_tol    = ls_ekpo-uebto
        requisitioner   = ls_ekpo-afnam
        acct_assignment = ls_ekpo-knttp ) TO et_items.
    ENDLOOP.

    IF et_items IS INITIAL.
      raise_msg( iv_number = 006 iv_v1 = iv_docno ).
    ENDIF.
    SORT et_items BY doc_item.
  ENDMETHOD.

  METHOD load_delivery.
    " Delivery must reference a STO and be goods-issued from the supplying plant
    SELECT SINGLE vgbel FROM lips WHERE vbeln = @iv_docno INTO @DATA(lv_sto).
    IF sy-subrc <> 0.
      raise_msg( iv_number = 001 iv_v1 = iv_docno ).
    ENDIF.
    IF lv_sto IS INITIAL.
      raise_msg( iv_number = 005 iv_v1 = iv_docno ).
    ENDIF.
    SELECT SINGLE @abap_true FROM ekbe
      WHERE ebeln = @lv_sto AND vgabe = '8' AND belnr = @iv_docno
      INTO @DATA(lv_ref).
    IF lv_ref <> abap_true.
      raise_msg( iv_number = 005 iv_v1 = iv_docno ).
    ENDIF.

    SELECT posnr, vgpos, matnr, arktx, lfimg, vrkme, charg, bwtar, uebto, uebtk
      FROM lips WHERE vbeln = @iv_docno
      INTO TABLE @DATA(lt_lips).

    LOOP AT lt_lips INTO DATA(ls_lips).
      DATA(lv_ebelp) = CONV ebelp( ls_lips-vgpos ).

      " Open qty = total issued - total received, as in SD_DELIVERY_ITEMS_RECEIVE logic
      SELECT SUM( wamng ) AS issued, SUM( wemng ) AS received
        FROM eket WHERE ebeln = @lv_sto AND ebelp = @lv_ebelp
        INTO ( @DATA(lv_issued), @DATA(lv_received) ).
      CHECK ( lv_issued - lv_received ) >= ls_lips-lfimg.

      SELECT SINGLE lgort, afnam, knttp FROM ekpo
        WHERE ebeln = @lv_sto AND ebelp = @lv_ebelp
        INTO @DATA(ls_sto_item).

      APPEND VALUE #(
        doc_item        = lv_ebelp
        deliv_item      = ls_lips-posnr
        material        = ls_lips-matnr
        material_text   = ls_lips-arktx
        plant           = iv_plant
        stor_loc        = ls_sto_item-lgort
        batch           = ls_lips-charg
        val_type        = ls_lips-bwtar
        uom             = ls_lips-vrkme
        order_qty       = lv_issued
        open_qty        = ls_lips-lfimg
        max_qty         = ls_lips-lfimg
        entry_qty       = ls_lips-lfimg          " delivery: user does not key the qty (9003)
        unlimited       = ls_lips-uebtk
        over_del_tol    = ls_lips-uebto
        requisitioner   = ls_sto_item-afnam
        acct_assignment = ls_sto_item-knttp ) TO et_items.
    ENDLOOP.

    IF et_items IS INITIAL.
      raise_msg( iv_number = 006 iv_v1 = iv_docno ).
    ENDIF.
    SORT et_items BY deliv_item.
  ENDMETHOD.

  METHOD get_sloc_data.
    CLEAR: ev_text, ev_bin.
    SELECT SINGLE lgobe FROM t001l WHERE werks = @iv_plant AND lgort = @iv_sloc INTO @ev_text.
    IF sy-subrc <> 0.
      ev_text = 'N/A'.
    ENDIF.
    IF iv_material IS NOT INITIAL.
      SELECT SINGLE lgpbe FROM mard
        WHERE matnr = @iv_material AND werks = @iv_plant AND lgort = @iv_sloc
        INTO @ev_bin.
    ENDIF.
  ENDMETHOD.

  METHOD enrich_item.
    IF cs_item-material IS NOT INITIAL.
      SELECT SINGLE maktx FROM makt WHERE matnr = @cs_item-material AND spras = @sy-langu
        INTO @DATA(lv_text).
      IF sy-subrc = 0.
        cs_item-material_text = lv_text.
      ENDIF.
      SELECT SINGLE sernp FROM marc WHERE matnr = @cs_item-material AND werks = @cs_item-plant
        INTO @cs_item-serial_profile.
    ENDIF.
    get_sloc_data( EXPORTING iv_plant = cs_item-plant iv_material = cs_item-material iv_sloc = cs_item-stor_loc
                   IMPORTING ev_text = cs_item-stor_loc_text ev_bin = cs_item-fixed_bin ).
  ENDMETHOD.
ENDCLASS.
