"! Replaces the PAI checks of 9003 / 9005: SLoc, WM material, decimals, tolerance, serials
CLASS zcl_lm_gr_wm_checks DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES: BEGIN OF ty_qty_in,
             doc_type       TYPE c LENGTH 1,
             uom            TYPE meins,
             entry_qty      TYPE menge_d,
             order_qty      TYPE menge_d,
             open_qty       TYPE menge_d,
             max_qty        TYPE menge_d,
             unlimited      TYPE xfeld,
             over_del_tol   TYPE uebto,
             serial_profile TYPE serail,
           END OF ty_qty_in.

    "! lf_validate_lgort_9003 plus the WM material check (MLGN) of the WM transaction
    CLASS-METHODS check_sloc
      IMPORTING iv_plant TYPE werks_d iv_sloc TYPE lgort_d iv_material TYPE matnr iv_whse TYPE lgnum
      RETURNING VALUE(rt_msg) TYPE zcx_lm_gr_wm=>tt_msg.

    "! gf_chk_qty_basic, lf_chk_qty_over_tol_00, lf_chk_qty_in_tol_00
    CLASS-METHODS check_qty
      IMPORTING is_in TYPE ty_qty_in
      RETURNING VALUE(rt_msg) TYPE zcx_lm_gr_wm=>tt_msg.

    "! serial number count and decimals
    CLASS-METHODS check_serials
      IMPORTING iv_serial_profile TYPE serail iv_entry_qty TYPE menge_d iv_count TYPE i
      RETURNING VALUE(rt_msg) TYPE zcx_lm_gr_wm=>tt_msg.

    CLASS-METHODS is_wm_location
      IMPORTING iv_plant TYPE werks_d iv_sloc TYPE lgort_d
      RETURNING VALUE(rv_wm) TYPE abap_bool.
ENDCLASS.

CLASS zcl_lm_gr_wm_checks IMPLEMENTATION.

  METHOD is_wm_location.
    SELECT SINGLE @abap_true FROM t320 WHERE werks = @iv_plant AND lgort = @iv_sloc INTO @rv_wm.
  ENDMETHOD.

  METHOD check_sloc.
    IF iv_sloc IS INITIAL.
      APPEND zcx_lm_gr_wm=>mk( iv_number = 008 iv_v1 = '' ) TO rt_msg.
      RETURN.
    ENDIF.
    SELECT SINGLE @abap_true FROM t001l WHERE werks = @iv_plant AND lgort = @iv_sloc INTO @DATA(lv_ok).
    IF lv_ok <> abap_true.
      APPEND zcx_lm_gr_wm=>mk( iv_number = 015 iv_v1 = iv_sloc iv_v2 = iv_plant ) TO rt_msg.
      RETURN.
    ENDIF.
    " WM location: the material must be set up for the user's warehouse
    IF iv_material IS NOT INITIAL AND is_wm_location( iv_plant = iv_plant iv_sloc = iv_sloc ) = abap_true.
      SELECT SINGLE @abap_true FROM mlgn WHERE matnr = @iv_material AND lgnum = @iv_whse INTO @DATA(lv_mlgn).
      IF lv_mlgn <> abap_true.
        APPEND zcx_lm_gr_wm=>mk( iv_number = 009 iv_v1 = iv_material iv_v2 = iv_whse ) TO rt_msg.
      ENDIF.
    ENDIF.
  ENDMETHOD.

  METHOD check_qty.
    IF is_in-entry_qty < 0.
      APPEND zcx_lm_gr_wm=>mk( iv_number = 014 ) TO rt_msg.
      RETURN.
    ENDIF.
    CHECK is_in-entry_qty > 0.

    " Decimals allowed by the unit of measure
    SELECT SINGLE decan FROM t006 WHERE msehi = @is_in-uom INTO @DATA(lv_dec).
    IF sy-subrc = 0.
      IF frac( CONV decfloat34( is_in-entry_qty ) * ipow( base = 10 exp = lv_dec ) ) <> 0.
        APPEND zcx_lm_gr_wm=>mk( iv_number = 013 iv_v1 = is_in-uom ) TO rt_msg.
        RETURN.
      ENDIF.
    ENDIF.

    IF is_in-doc_type = zcl_lm_gr_wm_document=>gc_type_delivery.
      IF is_in-entry_qty > is_in-open_qty.
        APPEND zcx_lm_gr_wm=>mk( iv_number = 024 iv_v1 = |{ is_in-entry_qty - is_in-open_qty }| ) TO rt_msg.
      ENDIF.
      RETURN.
    ENDIF.

    CHECK is_in-unlimited <> abap_true.
    " Qty already received before this entry = order qty - open qty
    DATA(lv_total) = is_in-entry_qty + ( is_in-order_qty - is_in-open_qty ).
    IF lv_total > is_in-max_qty.                           " over tolerance: stop
      APPEND zcx_lm_gr_wm=>mk( iv_number = 011 iv_v1 = |{ lv_total - is_in-max_qty }| ) TO rt_msg.
    ELSEIF lv_total > is_in-order_qty AND is_in-over_del_tol <> 0.   " within tolerance: confirm popup became a warning
      APPEND zcx_lm_gr_wm=>mk( iv_number = 012 iv_severity = if_abap_behv_message=>severity-warning
                               iv_v1 = |{ lv_total - is_in-order_qty }| ) TO rt_msg.
    ENDIF.
  ENDMETHOD.

  METHOD check_serials.
    CHECK iv_serial_profile IS NOT INITIAL AND iv_entry_qty > 0.
    IF frac( CONV decfloat34( iv_entry_qty ) ) <> 0.
      APPEND zcx_lm_gr_wm=>mk( iv_number = 017 ) TO rt_msg.
      RETURN.
    ENDIF.
    IF iv_count <> iv_entry_qty.
      APPEND zcx_lm_gr_wm=>mk( iv_number = 016 iv_v1 = |{ iv_count }| iv_v2 = |{ CONV i( iv_entry_qty ) }| ) TO rt_msg.
    ENDIF.
  ENDMETHOD.
ENDCLASS.
