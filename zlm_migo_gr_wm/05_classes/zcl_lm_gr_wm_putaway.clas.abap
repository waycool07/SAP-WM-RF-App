"! Replaces the hand-off in PROCESS_F1_9004: after posting at a WM site the material document
"! carries a transfer requirement (MSEG-TBNUM). The old code EXPORTed it to ABAP memory and
"! called ZLM_BIN_TO_BIN_PUT. Here the TR is read and stored on the receipt.
"! Phase 6 (bin-to-bin RAP app) consumes PutawayTrNumber and Warehouse as explicit parameters.
CLASS zcl_lm_gr_wm_putaway DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES: BEGIN OF ty_tr,
             lgnum TYPE lgnum,
             tbnum TYPE tbnum,
           END OF ty_tr.

    CLASS-METHODS get_transfer_requirement
      IMPORTING iv_mblnr TYPE mblnr iv_mjahr TYPE mjahr
      EXPORTING es_tr    TYPE ty_tr
      RAISING   zcx_lm_gr_wm.
ENDCLASS.

CLASS zcl_lm_gr_wm_putaway IMPLEMENTATION.
  METHOD get_transfer_requirement.
    CLEAR es_tr.
    " As the dynpro: items of the document that carry a warehouse; one TR assumed for all WM items
    SELECT lgnum, tbnum FROM mseg
      WHERE mblnr = @iv_mblnr AND mjahr = @iv_mjahr AND lgnum <> @space AND tbnum <> @space
      ORDER BY zeile
      INTO TABLE @DATA(lt_tr) UP TO 1 ROWS.
    IF lt_tr IS INITIAL.
      RAISE EXCEPTION NEW zcx_lm_gr_wm( zcx_lm_gr_wm=>mk( iv_number = 023 iv_v1 = iv_mblnr ) ).
    ENDIF.
    es_tr = VALUE #( lgnum = lt_tr[ 1 ]-lgnum tbnum = lt_tr[ 1 ]-tbnum ).
  ENDMETHOD.
ENDCLASS.
