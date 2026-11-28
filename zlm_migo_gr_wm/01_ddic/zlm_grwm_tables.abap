"======================================================================
" 01 DATABASE TABLES  (ADT: New > Dictionary > Database Table)
" Draft tables ZLM_GRWM_HDR_D / _ITM_D / _SER_D: generate with the
" quick fix "Create draft table" on the BDEF. Do not write by hand.
"======================================================================

@EndUserText.label : 'GR WM - Receipt header'
@AbapCatalog.enhancement.category : #NOT_EXTENSIBLE
@AbapCatalog.tableCategory : #TRANSPARENT
@AbapCatalog.deliveryClass : #A
@AbapCatalog.dataMaintenance : #RESTRICTED
define table zlm_grwm_hdr {
  key client            : abap.clnt not null;
  key gr_uuid           : sysuuid_x16 not null;
  doc_number            : ebeln;            " 9001 Doc number (PO/STO/SA/Delivery)
  doc_type              : abap.char(1);     " P = PO/STO/SA, D = Delivery
  delivery_note         : xblnr;            " 9001 Packing slip
  plant                 : werks_d;          " from user PID WRK
  warehouse             : lgnum;            " from RF user profile
  user_sloc             : lgort_d;          " from user PID LAG
  status                : abap.char(1);     " N = open, P = posted
  mat_doc               : mblnr;
  mat_doc_year          : mjahr;
  putaway_tr            : tbnum;            " WM transfer requirement
  created_by            : abp_creation_user;
  created_at            : abp_creation_tstmpl;
  last_changed_by       : abp_lastchange_user;
  last_changed_at       : abp_lastchange_tstmpl;
  local_last_changed_at : abp_locinst_lastchange_tstmpl;
}

@EndUserText.label : 'GR WM - Receipt item'
@AbapCatalog.enhancement.category : #NOT_EXTENSIBLE
@AbapCatalog.tableCategory : #TRANSPARENT
@AbapCatalog.deliveryClass : #A
@AbapCatalog.dataMaintenance : #RESTRICTED
define table zlm_grwm_itm {
  key client            : abap.clnt not null;
  key item_uuid         : sysuuid_x16 not null;
  gr_uuid               : sysuuid_x16;
  doc_item              : ebelp;            " PO item
  deliv_item            : posnr;            " Delivery item
  material              : matnr;            " 40 chars, no 18 char limit
  material_text         : maktx;
  plant                 : werks_d;
  stor_loc              : lgort_d;          " 9003 receiving SLoc
  stor_loc_text         : lgobe;
  fixed_bin             : lgpbe;
  batch                 : charg_d;
  val_type              : bwtar_d;
  stock_type            : insmk;
  uom                   : meins;
  @Semantics.quantity.unitOfMeasure : 'zlm_grwm_itm.uom'
  order_qty             : abap.quan(13,3);
  @Semantics.quantity.unitOfMeasure : 'zlm_grwm_itm.uom'
  open_qty              : abap.quan(13,3);
  @Semantics.quantity.unitOfMeasure : 'zlm_grwm_itm.uom'
  max_qty               : abap.quan(13,3);  " order qty + over-delivery tolerance
  @Semantics.quantity.unitOfMeasure : 'zlm_grwm_itm.uom'
  entry_qty             : abap.quan(13,3);  " 9003 qty / 9005 new qty
  unlimited             : xfeld;
  over_del_tol          : uebto;
  serial_profile        : serail;
  requisitioner         : afnam;
  acct_assignment       : knttp;
  put_stor_type         : ltap_nltyp;       " 9004 Dst StoTyp (set by putaway)
  put_bin               : ltap_nlpla;       " 9004 Dst Bin   (set by putaway)
  local_last_changed_at : abp_locinst_lastchange_tstmpl;
}

@EndUserText.label : 'GR WM - Serial numbers'
@AbapCatalog.enhancement.category : #NOT_EXTENSIBLE
@AbapCatalog.tableCategory : #TRANSPARENT
@AbapCatalog.deliveryClass : #A
@AbapCatalog.dataMaintenance : #RESTRICTED
define table zlm_grwm_ser {
  key client            : abap.clnt not null;
  key ser_uuid          : sysuuid_x16 not null;
  gr_uuid               : sysuuid_x16;
  item_uuid             : sysuuid_x16;
  serial_no             : gernr;            " 18 chars in all releases
  local_last_changed_at : abp_locinst_lastchange_tstmpl;
}
