#!/usr/bin/env python3
"""Sinh báo cáo Power BI (định dạng PBIR) cho dashboard NYC Yellow Taxi 2024-2025.

Chạy:  python gen_report.py [thư_mục_ra] [--no-measures]
  - thư_mục_ra mặc định: ./out/TLC_Dashboard.Report
  - --no-measures : không dùng measure của mô hình (bỏ 4 thẻ trang 10, thẻ giá TB trang 1 dùng trung bình cột)

Tên bảng/cột lấy theo ssis\\README_buoc8.md và dbt_transformer\\model\\bi\\*.sql.
Muốn đổi bố cục, màu, thêm biểu đồ: sửa phần PAGES ở cuối file rồi chạy lại.
"""
import json, os, shutil, sys

SCH = "https://developer.microsoft.com/json-schemas/fabric/item/report/definition"
W, H = 1280, 720

# ---------------------------------------------------------------- màu
NAVY, YELLOW, INK, MUTED, LINE, PAGE_BG, WHITE = "#1F3A5F", "#2F6DB5", "#1F2A44", "#5B6575", "#E3E6EB", "#F3F4F7", "#FFFFFF"
ACCENT, ACCENT2, GREY = "#2F6DB5", "#F2A93B", "#9AA5B4"   # YELLOW giữ tên cũ nhưng nay là xanh nhấn
# Okabe-Ito (an toàn cho người mù màu), thứ tự cố định
# Bảng màu hạn chế: xanh nhấn, cam nhạt (chuỗi thứ hai), rồi các sắc xanh nhạt và xám
PALETTE = ["#2F6DB5", "#F2A93B", "#8FB8E0", "#7A8696", "#C5CCD6", "#1F3A5F", "#5B8F8A", "#E3C48A"]

USE_EXT = "--no-measures" not in sys.argv   # dùng measure có sẵn trong mô hình (bảng _Do_luong, theo README bước 8)
MEAS_TABLE = "_Do_luong"


# ---------------------------------------------------------------- tiện ích JSON
def lit(v):
    if isinstance(v, bool):
        return {"expr": {"Literal": {"Value": "true" if v else "false"}}}
    if isinstance(v, (int, float)):
        return {"expr": {"Literal": {"Value": f"{v}D"}}}
    return {"expr": {"Literal": {"Value": "'" + str(v).replace("'", "''") + "'"}}}


def solid(hex_):
    return {"solid": {"color": lit(hex_)}}


def entity(ent, ext=False):
    r = {"Entity": ent}
    if ext:
        r["Schema"] = EXT_NAME
    return {"SourceRef": r}


def column(ent, prop):
    return {"Column": {"Expression": entity(ent), "Property": prop}}


FUNC = {"Sum": 0, "Avg": 1, "Min": 3, "Max": 4}


class F:
    """Một trường dữ liệu trong visual."""

    def __init__(self, kind, ent, prop, label=None, fn=None):
        self.kind, self.ent, self.prop, self.label, self.fn = kind, ent, prop, label, fn
        self.fmt = None          # chuỗi định dạng riêng của visual (chỉ đặt cho bảng, ma trận, thẻ)

    def expr(self):
        if self.kind == "col":
            return column(self.ent, self.prop)
        if self.kind == "agg":
            return {"Aggregation": {"Expression": column(self.ent, self.prop), "Function": FUNC[self.fn]}}
        return {"Measure": {"Expression": entity(self.ent), "Property": self.prop}}

    def ref(self):
        if self.kind == "col":
            return f"{self.ent}.{self.prop}"
        if self.kind == "agg":
            return f"{self.fn}({self.ent}.{self.prop})"
        return f"{self.ent}.{self.prop}"

    def native(self):
        if self.kind == "agg":
            return f"{self.fn} of {self.prop}"
        return self.prop

    def projection(self, with_format=False):
        p = {"field": self.expr(), "queryRef": self.ref(), "nativeQueryRef": self.native()}
        if self.label:
            p["displayName"] = self.label
        if with_format and self.fmt:
            p["format"] = self.fmt
        elif with_format and self.kind == "agg":
            dec = self.fn == "Avg" or any(k in self.prop for k in ("avg", "pct", "tien_moi", "revenue", "so_tien"))
            p["format"] = "#,0.00" if (self.fn == "Avg" or any(k in self.prop for k in ("avg", "pct", "tien_moi"))) else "#,0"
        return p


def thou(f):
    f.fmt = "#,0,"   # hiển thị theo nghìn
    return f


def C(ent, prop, label=None): return F("col", ent, prop, label)
def S(ent, prop, label=None): return F("agg", ent, prop, label, "Sum")
def A(ent, prop, label=None): return F("agg", ent, prop, label, "Avg")
def M(prop, label=None): return F("mea", MEAS_TABLE, prop, label)


def cond_in(f, values, negate=False):
    c = {"In": {"Expressions": [{"Column": {"Expression": {"SourceRef": {"Source": "t"}}, "Property": f.prop}}],
                "Values": [[{"Literal": {"Value": "'" + v + "'"}}] for v in values]}}
    return {"Condition": {"Not": {"Expression": c}} if negate else c}


def num_filter(name, f, value):
    c = {"In": {"Expressions": [{"Column": {"Expression": {"SourceRef": {"Source": "t"}}, "Property": f.prop}}],
                "Values": [[{"Literal": {"Value": f"{value}L"}}]]}}
    return {"name": name, "field": f.expr(), "type": "Categorical",
            "filter": {"Version": 2, "From": [{"Name": "t", "Entity": f.ent, "Type": 0}], "Where": [{"Condition": c}]},
            "howCreated": "User"}


def cat_filter(name, f, values, negate=False):
    return {"name": name, "field": f.expr(), "type": "Categorical",
            "filter": {"Version": 2, "From": [{"Name": "t", "Entity": f.ent, "Type": 0}],
                       "Where": [cond_in(f, values, negate)]},
            "howCreated": "User"}


# ---------------------------------------------------------------- visual
def container_objects(title=None, bg=None, border=None):
    o = {}
    if title:
        o["title"] = [{"properties": {"show": lit(True), "text": lit(title)}}]
    else:
        o["title"] = [{"properties": {"show": lit(False)}}]
    if bg:
        o["background"] = [{"properties": {"show": lit(True), "color": solid(bg), "transparency": lit(0)}}]
    if border is False:
        o["border"] = [{"properties": {"show": lit(False)}}]
    return o


class V:
    def __init__(self, vtype, title=None, roles=None, sort=None, objects=None, filters=None,
                 sync=None, flat_sort=True):
        self.vtype, self.title, self.roles = vtype, title, roles or {}
        self.sort, self.objects, self.filters, self.sync = sort, objects, filters or [], sync

    def build(self, name, x, y, w, h, z):
        vis = {"visualType": self.vtype}
        if self.roles:
            qs = {}
            for role, fields in self.roles.items():
                fields = fields if isinstance(fields, list) else [fields]
                fmt = self.vtype in ("tableEx", "pivotTable") or (self.vtype == "card" and getattr(self, "plain_fmt", False))
                qs[role] = {"projections": [f.projection(with_format=fmt) for f in fields]}
            query = {"queryState": qs}
            if self.sort:
                fld, direction = self.sort
                query["sortDefinition"] = {"sort": [{"field": fld.expr(), "direction": direction}], "isDefaultSort": False}
            vis["query"] = query
        if self.objects:
            vis["objects"] = self.objects
        is_text = self.vtype == "textbox"
        vis["visualContainerObjects"] = self.container_override if hasattr(self, "container_override") else container_objects(self.title)
        if self.sync:
            vis["syncGroup"] = {"groupName": self.sync, "fieldChanges": True, "filterChanges": True}
        if not is_text:
            vis["drillFilterOtherVisuals"] = True
        d = {"$schema": f"{SCH}/visualContainer/2.7.0/schema.json", "name": name,
             "position": {"x": x, "y": y, "z": z, "height": h, "width": w, "tabOrder": z},
             "visual": vis}
        if self.filters:
            d["filterConfig"] = {"filters": self.filters}
        return d


def ordered(vtype, title, cat, y, series=None, sort_desc=False, extra_cat=None, objects=None, filters=None):
    cats = [cat] + ([extra_cat] if extra_cat else [])
    roles = {"Category": cats, "Y": y if isinstance(y, list) else [y]}
    if series:
        roles["Series"] = [series]
    sort = (y if not isinstance(y, list) else y[0], "Descending") if sort_desc else (cat, "Ascending")
    if objects is None and vtype in ("lineChart", "columnChart", "clusteredColumnChart", "hundredPercentStackedColumnChart"):
        if cat.prop == "Nhan":
            objects = {"categoryAxis": [{"properties": {"fontSize": lit(8)}}]}
        elif cat.prop in ("month_num", "dow"):
            objects = {"categoryAxis": [{"properties": {"axisType": lit("Categorical")}}]}
    return V(vtype, title, roles, sort, objects, filters)


def card(label, field, units=1, prec=0):
    f = field
    f.label = label
    obj = {"labels": [{"properties": {"color": solid(NAVY), "fontSize": lit(26),
                                      "labelDisplayUnits": lit(units), "labelPrecision": lit(prec)}}],
           "categoryLabels": [{"properties": {"show": lit(True), "color": solid(MUTED), "fontSize": lit(11)}}]}
    v = V("card", None, {"Values": [f]}, None, obj)
    v.plain_fmt = (units == 1)
    return v


def slicer(title, field, mode, group):
    obj = {"data": [{"properties": {"mode": lit(mode)}}],
           "header": [{"properties": {"show": lit(False)}}]}
    return V("slicer", title, {"Values": [field]}, None, obj, sync=group)


def table(title, fields, sort=None, totals=False):
    obj = None if totals else {"total": [{"properties": {"totals": lit(False)}}]}
    return V("tableEx", title, {"Values": fields}, sort, obj)


def matrix(title, rows, cols, values, heat=None):
    roles = {"Rows": rows, "Values": values}
    if cols:
        roles["Columns"] = cols
    obj = None
    if heat is not None:
        f = heat
        obj = {"values": [{"properties": {"backColor": {"solid": {"color": {"expr": {"FillRule": {
            "Input": f.expr(),
            "FillRule": {"linearGradient2": {
                "min": {"color": {"Literal": {"Value": "'#EEF4FB'"}}},
                "max": {"color": {"Literal": {"Value": "'#7FB0E3'"}}},
                "nullColoringStrategy": {"strategy": {"Literal": {"Value": "'asZero'"}}}}}}}}}}},
            "selector": {"data": [{"dataViewWildcard": {"matchingOption": 1}}], "metadata": f.ref()}}]}
    return V("pivotTable", title, roles, None, obj)


def textbox(paragraphs, bg=None, border=False):
    """paragraphs: list[(text, pt, bold, color)]"""
    paras = [{"textRuns": [{"value": t, "textStyle": {"fontSize": f"{pt}pt", **({"fontWeight": "bold"} if b else {}), "color": c}}]}
             for (t, pt, b, c) in paragraphs]
    v = V("textbox", None, None, None, {"general": [{"properties": {"paragraphs": paras}}]})
    v.container_override = container_objects(None, bg, None if border else False)
    return v


# ---------------------------------------------------------------- bố cục
CX0, CY0, CY1, GAP = 232, 76, 708, 12


def layout(rows, x0, x1, y0=CY0, y1=CY1):
    """rows: [(trọng_số_cao, [(trọng_số_rộng, V), ...]), ...] -> [(V,x,y,w,h)]"""
    out, tot_h = [], sum(r[0] for r in rows)
    avail_h = (y1 - y0) - GAP * (len(rows) - 1)
    y = y0
    for hw, cells in rows:
        h = avail_h * hw / tot_h
        tot_w = sum(c[0] for c in cells)
        avail_w = (x1 - x0) - GAP * (len(cells) - 1)
        x = x0
        for ww, v in cells:
            w = avail_w * ww / tot_w
            out.append((v, round(x), round(y), round(w), round(h)))
            x += w + GAP
        y += h + GAP
    return out


def side_panel(note):
    """Cột trái: 3 slicer dùng chung + ghi chú."""
    items = [
        (slicer("Năm", C("DimMonth", "year"), "Basic", "sl_year"), 16, 76, 200, 92),
        (slicer("Tháng", C("DimMonth", "month_num"), "Dropdown", "sl_month"), 16, 180, 200, 62),
        (slicer("Quận (nơi đón)", C("DimBorough", "borough"), "Basic", "sl_borough"), 16, 254, 200, 214),
        (textbox([("Cách đọc", 10, True, INK), (note, 9, False, MUTED)], bg=WHITE, border=True), 16, 480, 200, CY1 - 480),
    ]
    return items


# ---------------------------------------------------------------- các trang
def pages():
    P = []
    BM, BMt = "a06_borough_month", "trips"

    # 1 Tổng quan
    gia = (M("Gia_moi_chuyen") if USE_EXT else A("a10_month_components", "total_pt"))
    P.append(dict(
        name="p01_tongquan", title="1 Tổng quan", sub="Cơ bản 1: số chuyến, hành khách, doanh thu theo năm, tháng, ngày", side=True,
        note="Ba bộ lọc bên trên áp dụng cho các thẻ và hai biểu đồ theo tháng. Biểu đồ theo ngày lấy từ bảng ngày nên không đổi khi lọc. Số hành khách chưa tách theo quận.",
        rows=[(0.9, [(1, card("Tổng số chuyến", S(BM, "trips"))),
                      (1, card("Số hành khách", S("a01_month", "passengers"))),
                      (1, card("Doanh thu cước hợp lệ (triệu USD)", S(BM, "revenue_usd"), 1000000, 2)),
                      (1, card("Giá trung bình mỗi chuyến (USD)", gia, 1, 2))]),
              (2.2, [(0.8, ordered("lineChart", "Số chuyến theo tháng, mỗi năm một đường", C("DimMonth", "month_num", "Tháng"), S(BM, "trips", "Số chuyến"), C("DimMonth", "year", "Năm"))),
                     (1.25, ordered("clusteredColumnChart", "Số chuyến theo tháng", C("DimMonth", "Nhan", "Tháng"), S(BM, "trips", "Số chuyến")))]),
              (2.2, [(1, ordered("lineChart", "Số chuyến theo ngày", C("a01_day", "d", "Ngày"), S("a01_day", "trips", "Số chuyến")))])]))

    # 2 Doanh thu theo hãng
    rev = lambda t, lab="Doanh thu (USD)": S(t, "revenue_usd", lab)
    vend = lambda t: C(t, "vendor", "Hãng")
    P.append(dict(
        name="p02_hang", title="2 Doanh thu theo hãng", sub="Cơ bản 2: doanh thu theo quận và hãng (CMT, VTS) ở bốn mốc thời gian", side=True,
        note="Bộ lọc Quận áp dụng cho cả bốn biểu đồ; Năm và Tháng áp dụng cho biểu đồ theo tháng. Doanh thu là tổng tiền chuyến có cước hợp lệ.",
        rows=[(1, [(0.75, ordered("columnChart", "Theo năm", C("a02_vendor_year", "borough", "Quận"), rev("a02_vendor_year"), vend("a02_vendor_year"), extra_cat=None)),
                   (1.25, ordered("columnChart", "Theo tháng", C("DimMonth", "Nhan", "Tháng"), rev("a02_vendor_month"), vend("a02_vendor_month")))]),
              (1, [(1, ordered("columnChart", "Theo ngày", C("a02_vendor_day", "d", "Ngày"), rev("a02_vendor_day"), vend("a02_vendor_day"))),
                   (1, ordered("columnChart", "Theo giờ đón", C("a02_vendor_hour", "hr", "Giờ"), rev("a02_vendor_hour"), vend("a02_vendor_hour")))])]))

    # 3 Thanh toán
    PB = "a03_payment_borough_month"
    P.append(dict(
        name="p03_thanhtoan", title="3 Thanh toán", sub="Cơ bản 3: hình thức thanh toán theo tháng và theo quận", side=True,
        note="Lọc được theo Năm, Tháng, Quận. Nhóm 0 đến 5 là mã thanh toán gốc; 9 là giá trị lạ.",
        rows=[(1.3, [(1, ordered("columnChart", "Số chuyến theo tháng và hình thức thanh toán", C("DimMonth", "Nhan", "Tháng"), S(PB, "trips", "Số chuyến"), C(PB, "payment", "Thanh toán")))]),
              (1.1, [(1.9, matrix("Quận × hình thức thanh toán", [C(PB, "borough", "Quận")], [C(PB, "payment", "Thanh toán")], [S(PB, "trips", "Số chuyến")], heat=S(PB, "trips"))),
                     (1, ordered("hundredPercentStackedBarChart", "Cơ cấu thanh toán theo quận", C(PB, "borough", "Quận"), S(PB, "trips", "Số chuyến"), C(PB, "payment", "Thanh toán")))])]))

    # 4 Lượt đón, trả
    EV = "a04_events"
    P.append(dict(
        name="p04_luotdon", title="4 Lượt đón và trả", sub="Cơ bản 4: lượt đón, lượt trả theo giờ, thứ và tháng", side=True,
        note="Thứ: 0 là Chủ nhật, 6 là Thứ bảy. Lượt trả tính theo giờ và ngày trả khách, nên tổng hai đường chênh nhẹ ở ranh giới tháng.",
        rows=[(1, [(1, ordered("lineChart", "Lượt đón và trả theo giờ", C(EV, "hr", "Giờ"), [S(EV, "pickups", "Lượt đón"), S(EV, "dropoffs", "Lượt trả")])),
                   (0.7, ordered("clusteredColumnChart", "Lượt đón theo thứ", C(EV, "dow", "Thứ"), S(EV, "pickups", "Lượt đón"))),
                   (1.5, ordered("lineChart", "Lượt đón theo tháng", C("DimMonth", "Nhan", "Tháng"), S(EV, "pickups", "Lượt đón")))]),
              (1, [(1, matrix("Lượt đón theo thứ (dòng) và giờ (cột), đơn vị nghìn lượt", [C(EV, "dow", "Thứ")], [C(EV, "hr", "Giờ")], [thou(S(EV, "pickups", "Lượt đón"))], heat=S(EV, "pickups")))])]))

    # 5 Hành khách, giá cước, quãng đường
    G = "a05_group_rate_distance"
    P.append(dict(
        name="p05_hanhkhach", title="5 Hành khách, giá cước, quãng đường", sub="Cơ bản 5: nhóm hành khách × mã giá cước × dải quãng đường (toàn kỳ)", side=False,
        rows=[(0.75, [(1, matrix("Nhóm hành khách × mã giá cước (số chuyến)", [C(G, "passenger_group", "Nhóm hành khách")], [C(G, "ratecode", "Mã giá cước")], [S(G, "trips", "Số chuyến")], heat=S(G, "trips")))]),
              (1.25, [(0.8, ordered("clusteredColumnChart", "Số chuyến theo nhóm hành khách", C(G, "passenger_group", "Nhóm hành khách"), S(G, "trips", "Số chuyến"))),
                      (1.1, ordered("hundredPercentStackedBarChart", "Cơ cấu mã giá cước theo dải quãng đường", C(G, "distance_band", "Dải quãng đường"), S(G, "trips", "Số chuyến"), C(G, "ratecode", "Mã giá cước"))),
                      (1.1, ordered("columnChart", "Số chuyến theo dải quãng đường", C(G, "distance_band", "Dải quãng đường"), S(G, "trips", "Số chuyến"), C(G, "passenger_group", "Nhóm hành khách")))])]))

    # 6 Hiệu quả theo quận
    K, KM = "a06_borough_kpi", "a06_borough_month"
    P.append(dict(
        name="p06_quan", title="6 Hiệu quả theo quận", sub="Cơ bản 6: chuyến, doanh thu, giá, quãng đường, tốc độ theo quận đón", side=True,
        note="Bảng KPI lấy theo toàn kỳ (lọc được theo Quận). Biểu đồ đường theo tháng lọc được theo Năm, Tháng, Quận. Tốc độ chỉ tính chuyến có đồng hồ hợp lý.",
        rows=[(0.6, [(1, card("Tổng số chuyến", S(K, "trips"))),
                      (1, card("Doanh thu cước hợp lệ (triệu USD)", S(K, "revenue_usd"), 1000000, 2))]),
              (2.1, [(2.2, table("KPI theo quận", [C(K, "borough", "Quận"), S(K, "trips", "Số chuyến"), S(K, "revenue_usd", "Doanh thu (USD)"),
                                                   S(K, "avg_total_usd", "Giá TB/chuyến (USD)"), S(K, "avg_distance_mi", "Quãng đường TB (mi)"),
                                                   S(K, "avg_speed_mph", "Tốc độ TB (mph)")], (S(K, "trips"), "Descending"))),
                     (1, ordered("barChart", "Số chuyến theo quận", C(K, "borough", "Quận"), S(K, "trips", "Số chuyến"), sort_desc=True))]),
              (1.3, [(1, ordered("lineChart", "Doanh thu theo tháng và quận", C("DimMonth", "Nhan", "Tháng"), S(KM, "revenue_usd", "Doanh thu (USD)"), C(KM, "borough", "Quận")))])]))

    # 7 Tuyến phổ biến
    R, RB = "a07_top_routes", "a07_top_routes_by_borough"
    P.append(dict(
        name="p07_tuyen", title="7 Tuyến phổ biến", sub="Cơ bản 7: 50 tuyến đông nhất và 10 tuyến đông nhất của từng quận đón (toàn kỳ)", side=False,
        rows=[(1, [(1, table("Tuyến đông nhất toàn thành phố", [C(R, "pu_zone", "Khu đón"), C(R, "do_zone", "Khu trả"), S(R, "trips", "Số chuyến"),
                                                                S(R, "revenue_usd", "Doanh thu (USD)"), S(R, "avg_distance_mi", "Quãng đường TB (mi)")], (S(R, "trips"), "Descending"))),
                   (1, table("Top 10 theo quận đón", [C(RB, "pu_borough", "Quận đón"), S(RB, "rk", "Hạng"), C(RB, "pu_zone", "Khu đón"), C(RB, "do_zone", "Khu trả"),
                                                      S(RB, "trips", "Số chuyến")], (S(RB, "trips"), "Descending")))])]))

    # 8 Cấu phần doanh thu
    L = "a08_long"
    P.append(dict(
        name="p08_cauphan", title="8 Cấu phần doanh thu", sub="Cơ bản 8: cước, phụ phí, thuế, tiền boa, phí cầu đường... theo quận và năm", side=True,
        note="Lọc được theo Quận. Chỉ tính chuyến có cước hợp lệ. Phí CBD chỉ có từ 2025 nên cột 2024 rỗng là đúng.",
        rows=[(0.7, [(1, card("Tổng doanh thu cước hợp lệ (triệu USD)", S("a08_revenue_components", "total"), 1000000, 2)),
                      (1, card("Số chuyến có cước hợp lệ", S("a08_revenue_components", "trips")))]),
              (1.4, [(1, ordered("columnChart", "Cấu phần doanh thu theo quận", C(L, "borough", "Quận"), S(L, "so_tien", "Số tiền (USD)"), C(L, "thanh_phan", "Cấu phần"))),
                     (1, ordered("columnChart", "Cấu phần doanh thu theo năm", C(L, "yr", "Năm"), S(L, "so_tien", "Số tiền (USD)"), C(L, "thanh_phan", "Cấu phần")))]),
              (1.5, [(1, ordered("hundredPercentStackedBarChart", "Tỷ trọng cấu phần theo quận", C(L, "borough", "Quận"), S(L, "so_tien", "Số tiền (USD)"), C(L, "thanh_phan", "Cấu phần")))])]))

    # 9 Mã giá cước
    T = "a09_ratecode_tip_speed"
    rc = C(T, "ratecode", "Mã giá cước")
    P.append(dict(
        name="p09_magiacuoc", title="9 Mã giá cước", sub="Nâng cao 1: tiền boa, tốc độ, thời gian chuyến, tỷ lệ trả thẻ theo mã giá cước (toàn kỳ)", side=False,
        rows=[(1, [(1, ordered("clusteredColumnChart", "Tỷ lệ chuyến trả bằng thẻ (%)", rc, S(T, "pct_card", "Trả thẻ (%)"))),
                   (1, ordered("clusteredColumnChart", "Tiền boa so với cước, chuyến trả thẻ (%)", rc, S(T, "tip_pct_of_fare", "Boa/cước (%)")))]),
              (1, [(1, ordered("clusteredColumnChart", "Tốc độ trung bình (mph)", rc, S(T, "avg_speed_mph", "Tốc độ (mph)"))),
                   (1, ordered("clusteredColumnChart", "Thời gian chuyến trung bình (phút)", rc, S(T, "avg_minutes", "Phút")))])]))

    # 10 Thay đổi doanh thu
    LC, MX, MY = "a10_long", "a11_month_mix", "a12_mom_yoy"
    top = []
    if USE_EXT:
        pin = lambda c: (setattr(c, "filters", [num_filter("ym", C("DimMonth", "ym"), 202505)]), c)[1]
        top = [(0.8, [(1, pin(card("Doanh thu 05/2025 (triệu USD)", M("Doanh_thu_thang"), 1000000, 2))),
                      (1, pin(card("Thay đổi so với 04/2025 (triệu USD)", M("Doanh_thu_doi"), 1000000, 2))),
                      (1, pin(card("Do số chuyến (triệu USD)", M("Hieu_ung_luong"), 1000000, 2))),
                      (1, pin(card("Do giá mỗi chuyến (triệu USD)", M("Hieu_ung_gia"), 1000000, 2)))])]
    P.append(dict(
        name="p10_thaydoi", title="10 Thay đổi doanh thu", sub="Nâng cao 2, 3, 4: so sánh tháng, tách hiệu ứng lượng và giá, cơ cấu mã giá cước, MoM và YoY", side=True,
        note="Bốn thẻ trên cùng cố định ở tháng 05/2025 so với 04/2025: thay đổi doanh thu = hiệu ứng số chuyến + hiệu ứng giá mỗi chuyến. Các biểu đồ bên dưới lọc được theo Năm, Tháng, Quận.",
        rows=top + [(1.4, [(1, ordered("columnChart", "Tiền mỗi chuyến theo cấu phần (USD)", C("DimMonth", "Nhan", "Tháng"), S(LC, "tien_moi_chuyen", "USD/chuyến"), C(LC, "thanh_phan", "Cấu phần"))),
                           (1, ordered("hundredPercentStackedColumnChart", "Cơ cấu mã giá cước theo tháng", C("DimMonth", "Nhan", "Tháng"), S(MX, "trips", "Số chuyến"), C(MX, "ratecode", "Mã giá cước")))]),
                    (1.2, [(1, ordered("lineChart", "Doanh thu: thay đổi so với tháng trước và cùng kỳ năm trước (%)", C("DimMonth", "Nhan", "Tháng"),
                                       [S(MY, "revenue_mom_pct", "MoM (%)"), S(MY, "revenue_yoy_pct", "YoY (%)")])),
                           (1, ordered("lineChart", "Số chuyến: MoM và YoY (%)", C("DimMonth", "Nhan", "Tháng"),
                                       [S(MY, "trips_mom_pct", "MoM (%)"), S(MY, "trips_yoy_pct", "YoY (%)")]))])]))

    # 11 Bản đồ
    Z, ZC = "a13_zone_volume", "taxi_zone_centroids"
    sc = V("scatterChart", "Lượt đón theo khu (mỗi bóng là một khu, kích thước theo số lượt đón)",
           {"Category": [C(ZC, "zone", "Khu")], "X": [A(ZC, "lon", "Kinh độ")], "Y": [A(ZC, "lat", "Vĩ độ")], "Size": [S(Z, "pickups", "Lượt đón")]},
           None, {"valueAxis": [{"properties": {"showAxisTitle": lit(False)}}], "categoryAxis": [{"properties": {"showAxisTitle": lit(False)}}]})
    P.append(dict(
        name="p11_bando", title="11 Bản đồ", sub="Nâng cao 5: lượt đón và trả theo khu vực (263 khu có tọa độ)", side=False,
        rows=[(1, [(1.5, sc),
                   (1, table("Top khu theo lượt đón", [C(Z, "Zone", "Khu"), C(Z, "Borough", "Quận"), S(Z, "pickups", "Lượt đón"), S(Z, "dropoffs", "Lượt trả")], (S(Z, "pickups"), "Descending")))])]))

    # 12 Khám phá OLAP
    O = "olap_cube_trip"
    def olap(level, **dims):
        fs = [cat_filter("lv", C(O, "date_level"), [level])]
        for i, k in enumerate(["borough", "ratecode", "payment_group", "vendor"]):
            v = dims.get(k, "ALL")
            fs.append(cat_filter(f"d{i}", C(O, k), ["ALL"], negate=(v is None)))
        return fs
    TR = S(O, "trips", "Số chuyến")
    P.append(dict(
        name="p12_olap", title="12 Khám phá OLAP", sub="Cube OLAP (ROLLUP thời gian × CUBE quận, mã giá cước, thanh toán, hãng): mỗi hình ghim một cấp", side=False,
        rows=[(0.7, [(1, card("Tổng số chuyến (cấp All)", S(O, "trips"))), (1, card("Tổng doanh thu cước hợp lệ (triệu USD)", S(O, "revenue_fare_ok"), 1000000, 2))]),
              (1.5, [(1, ordered("clusteredColumnChart", "Roll-up: số chuyến theo quý (mỗi năm một cột)", C(O, "qtr", "Quý"), TR, C(O, "yr", "Năm"), objects={"categoryAxis": [{"properties": {"axisType": lit("Categorical")}}]}, filters=olap("Quarter"))),
                     (1, matrix("Slice: quận × năm (số chuyến)", [C(O, "borough", "Quận")], [C(O, "yr", "Năm")], [TR], heat=S(O, "trips")))]),
              (1.5, [(1, matrix("Pivot: mã giá cước × hình thức thanh toán", [C(O, "ratecode", "Mã giá cước")], [C(O, "payment_group", "Thanh toán")], [TR], heat=S(O, "trips"))),
                     (1, ordered("columnChart", "Dice: số chuyến theo hãng và năm", C(O, "yr", "Năm"), TR, C(O, "vendor", "Hãng"), filters=olap("Year", vendor=None)))])]))
    # gắn bộ lọc cấp cube cho các hình cần ghim
    cells = [c for r in P[-1]["rows"] for c in r[1]]
    cells[0][1].filters = [cat_filter("lv", C(O, "date_level"), ["All"])] + [cat_filter(f"d{i}", C(O, k), ["ALL"]) for i, k in enumerate(["borough", "ratecode", "payment_group", "vendor"])]
    cells[1][1].filters = cells[0][1].filters
    cells[3][1].filters = olap("Year", borough=None)
    cells[4][1].filters = olap("All", ratecode=None, payment_group=None)
    return P


# ---------------------------------------------------------------- ghi file
def wjson(path, obj):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        json.dump(obj, f, ensure_ascii=False, indent=2)


def theme():
    txt = lambda size, color, face="Segoe UI": {"fontSize": size, "fontFace": face, "color": color}
    sc = lambda c: {"solid": {"color": c}}
    star = {
        "title": [{"show": True, "fontColor": sc(INK), "fontSize": 12, "bold": True, "alignment": "left", "fontFamily": "Segoe UI Semibold"}],
        "background": [{"show": True, "color": sc(WHITE), "transparency": 0}],
        "border": [{"show": True, "color": sc(LINE), "radius": 8, "width": 1}],
        "dropShadow": [{"show": False}],
        "legend": [{"show": True, "position": "Top", "fontSize": 10, "labelColor": sc(MUTED)}],
        "categoryAxis": [{"labelColor": sc(MUTED), "fontSize": 10, "showAxisTitle": False}],
        "valueAxis": [{"labelColor": sc(MUTED), "fontSize": 10, "showAxisTitle": False, "gridlineColor": sc("#ECEFF3")}],
        "padding": [{"top": 8, "bottom": 8, "left": 10, "right": 10}],
    }
    return {
        "name": "TLC Taxi",
        "dataColors": PALETTE,
        "background": WHITE, "foreground": INK, "tableAccent": ACCENT,
        "good": "#5B8F8A", "neutral": GREY, "bad": "#C0504D",
        "maximum": NAVY, "center": "#EEF4FB", "minimum": "#EEF4FB", "null": "#B8C0CC",
        "textClasses": {"label": txt(10, MUTED), "callout": txt(26, NAVY, "Segoe UI Semibold"),
                        "title": txt(12, INK, "Segoe UI Semibold"), "header": txt(11, INK, "Segoe UI Semibold")},
        "visualStyles": {
            "*": {"*": star},
            "page": {"*": {"background": [{"color": sc(PAGE_BG), "transparency": 0}],
                           "outspace": [{"color": sc("#E9EBEF")}]}},
            "tableEx": {"*": {"grid": [{"gridHorizontal": True, "gridHorizontalColor": sc("#ECEFF3"), "rowPadding": 2, "textSize": 9}],
                              "columnHeaders": [{"fontColor": sc(WHITE), "backColor": sc(NAVY), "bold": True, "fontSize": 9}],
                              "values": [{"fontSize": 9}]}},
            "pivotTable": {"*": {"columnHeaders": [{"fontColor": sc(WHITE), "backColor": sc(NAVY), "fontSize": 9}],
                                 "rowHeaders": [{"fontColor": sc(INK), "fontSize": 9}],
                                 "values": [{"fontSize": 9}],
                                 "grid": [{"rowPadding": 2}]}},
            "slicer": {"*": {"items": [{"fontColor": sc(INK), "textSize": 10}]}},
        },
    }


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    root = args[0] if args else os.path.join(os.path.dirname(os.path.abspath(__file__)), "out", "TLC_Dashboard.Report")
    if os.path.exists(root):
        shutil.rmtree(root)
    d = os.path.join(root, "definition")

    wjson(os.path.join(root, "definition.pbir"), {
        "$schema": "https://developer.microsoft.com/json-schemas/fabric/item/report/definitionProperties/2.0.0/schema.json",
        "version": "4.0", "datasetReference": {"byPath": {"path": "../TLC_Dashboard.SemanticModel"}}})
    wjson(os.path.join(d, "version.json"), {"$schema": f"{SCH}/versionMetadata/1.0.0/schema.json", "version": "2.0.0"})
    wjson(os.path.join(root, "StaticResources", "RegisteredResources", "TLC_theme.json"), theme())
    wjson(os.path.join(d, "report.json"), {
        "$schema": f"{SCH}/report/3.3.0/schema.json",
        "themeCollection": {
            "baseTheme": {"name": "CY24SU10", "reportVersionAtImport": {"visual": "2.0.0", "report": "2.0.0", "page": "2.0.0"}, "type": "SharedResources"},
            "customTheme": {"name": "TLC_theme.json", "reportVersionAtImport": {"visual": "2.7.0", "report": "3.3.0", "page": "2.1.0"}, "type": "RegisteredResources"}},
        "resourcePackages": [
            {"name": "SharedResources", "type": "SharedResources",
             "items": [{"name": "CY24SU10", "path": "BaseThemes/CY24SU10.json", "type": "BaseTheme"}]},
            {"name": "RegisteredResources", "type": "RegisteredResources",
             "items": [{"name": "TLC_theme.json", "path": "TLC_theme.json", "type": "CustomTheme"}]}],
        "settings": {"useStylableVisualContainerHeader": True, "defaultFilterActionIsDataFilter": True}})
    P = pages()
    wjson(os.path.join(d, "pages", "pages.json"), {
        "$schema": f"{SCH}/pagesMetadata/1.1.0/schema.json",
        "pageOrder": [p["name"] for p in P], "activePageName": P[0]["name"]})

    for pi, p in enumerate(P, 1):
        wjson(os.path.join(d, "pages", p["name"], "page.json"), {
            "$schema": f"{SCH}/page/2.1.0/schema.json", "name": p["name"], "displayName": p["title"],
            "displayOption": "FitToPage", "height": H, "width": W,
            "objects": {"background": [{"properties": {"color": solid(PAGE_BG), "transparency": lit(0)}}]}})
        items = []
        items.append((textbox([("NYC YELLOW TAXI 2024 – 2025", 18, True, WHITE), (p["title"].split(" ", 1)[1] + ": " + p["sub"], 10, False, "#C9D3E3")], bg=NAVY), 0, 0, W, 64))
        pass   # bỏ dải màu dưới header
        x0 = CX0 if p["side"] else 16
        if p["side"]:
            items += side_panel(p["note"])
        for v, x, y, w, h in layout(p["rows"], x0, W - 16):
            items.append((v, x, y, w, h))
        for vi, (v, x, y, w, h) in enumerate(items):
            nm = f"v{pi:02d}_{vi:02d}"
            wjson(os.path.join(d, "pages", p["name"], "visuals", nm, "visual.json"), v.build(nm, x, y, w, h, vi * 100))
    print("OK:", root, "-", len(P), "trang")


if __name__ == "__main__":
    main()
