CLASS zcx_lm_gr_wm DEFINITION PUBLIC INHERITING FROM cx_static_check FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES: BEGIN OF ty_msg,
             severity TYPE if_abap_behv_message=>t_severity,
             number   TYPE symsgno,
             v1       TYPE symsgv,
             v2       TYPE symsgv,
             v3       TYPE symsgv,
             v4       TYPE symsgv,
             text     TYPE string,        " set when the text comes from another API
           END OF ty_msg,
           tt_msg TYPE STANDARD TABLE OF ty_msg WITH EMPTY KEY.

    DATA ms_msg TYPE ty_msg READ-ONLY.

    CLASS-METHODS mk
      IMPORTING iv_number     TYPE symsgno
                iv_severity   TYPE if_abap_behv_message=>t_severity DEFAULT if_abap_behv_message=>severity-error
                iv_v1         TYPE clike OPTIONAL
                iv_v2         TYPE clike OPTIONAL
                iv_text       TYPE string OPTIONAL
      RETURNING VALUE(rs_msg) TYPE ty_msg.

    METHODS constructor IMPORTING is_msg TYPE ty_msg.
ENDCLASS.

CLASS zcx_lm_gr_wm IMPLEMENTATION.
  METHOD constructor.
    super->constructor( ).
    ms_msg = is_msg.
  ENDMETHOD.

  METHOD mk.
    rs_msg = VALUE #( severity = iv_severity number = iv_number
                      v1 = |{ iv_v1 }| v2 = |{ iv_v2 }| text = iv_text ).
  ENDMETHOD.
ENDCLASS.
