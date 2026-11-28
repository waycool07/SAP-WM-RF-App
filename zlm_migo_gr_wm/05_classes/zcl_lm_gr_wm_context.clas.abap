"! Replaces gm_get_user_mde, gm_get_wrk_lag_pids (user defaults)
CLASS zcl_lm_gr_wm_context DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES: BEGIN OF ty_defaults,
             plant TYPE werks_d,
             sloc  TYPE lgort_d,
             whse  TYPE lgnum,
           END OF ty_defaults.

    CLASS-METHODS get_defaults
      IMPORTING iv_user            TYPE syuname DEFAULT sy-uname
      RETURNING VALUE(rs_defaults) TYPE ty_defaults
      RAISING   zcx_lm_gr_wm.
ENDCLASS.

CLASS zcl_lm_gr_wm_context IMPLEMENTATION.
  METHOD get_defaults.
    " Plant and SLoc come from user parameter IDs WRK and LAG, same as the dynpro (gm_get_wrk_lag_pids)
    SELECT SINGLE parva FROM usr05 WHERE bname = @iv_user AND parid = 'WRK' INTO @rs_defaults-plant.
    SELECT SINGLE parva FROM usr05 WHERE bname = @iv_user AND parid = 'LAG' INTO @rs_defaults-sloc.

    " Warehouse comes from the RF user profile (gm_get_user_mde)
    DATA lt_xuser TYPE STANDARD TABLE OF lrf_wkqu WITH EMPTY KEY.
    CALL FUNCTION 'L_USER_DATA_GET'
      EXPORTING  i_uname        = iv_user
      TABLES     t_xuser        = lt_xuser
      EXCEPTIONS no_entry_found = 1
                 OTHERS         = 2.
    IF sy-subrc = 0.
      READ TABLE lt_xuser INTO DATA(ls_user) WITH KEY statu = 'X'.   " active profile, as in gm_get_user_mde
      IF sy-subrc = 0.
        rs_defaults-whse = ls_user-lgnum.
      ENDIF.
    ENDIF.

    IF rs_defaults-plant IS INITIAL OR rs_defaults-whse IS INITIAL.
      RAISE EXCEPTION NEW zcx_lm_gr_wm( zcx_lm_gr_wm=>mk( iv_number = 022 iv_v1 = iv_user ) ).
    ENDIF.
  ENDMETHOD.
ENDCLASS.
