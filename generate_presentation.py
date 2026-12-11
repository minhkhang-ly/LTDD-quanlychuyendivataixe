from __future__ import annotations

import math
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
from matplotlib.patches import FancyBboxPatch, FancyArrowPatch
from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_SHAPE, MSO_CONNECTOR
from pptx.enum.text import PP_ALIGN, MSO_ANCHOR
from pptx.util import Inches, Pt
from pptx.oxml import parse_xml
from pptx.oxml.ns import nsdecls

ROOT = Path(__file__).resolve().parent
ASSETS = ROOT / "assets"
OUT = ROOT / "BaoCao_CamBienChuyenDong_Dep.pptx"
ASSETS.mkdir(exist_ok=True)

NAVY = "0F172A"
CARD = "1E293B"
BORDER = "334155"
CYAN = "06B6D4"
BLUE = "3B82F6"
AMBER = "F59E0B"
RED = "EF4444"
WHITE = "F8FAFC"
TEXT = "CBD5E1"
MUTED = "94A3B8"
GREEN = "34D399"
FONT = "Segoe UI"


def rgb(value: str) -> RGBColor:
    return RGBColor.from_string(value)


def set_bg(slide, color=NAVY):
    fill = slide.background.fill
    fill.solid()
    fill.fore_color.rgb = rgb(color)


def rect(slide, x, y, w, h, fill=CARD, line=BORDER, radius=True, width=0.8):
    shape = slide.shapes.add_shape(
        MSO_SHAPE.ROUNDED_RECTANGLE if radius else MSO_SHAPE.RECTANGLE,
        Inches(x), Inches(y), Inches(w), Inches(h)
    )
    shape.fill.solid()
    shape.fill.fore_color.rgb = rgb(fill)
    shape.line.color.rgb = rgb(line)
    shape.line.width = Pt(width)
    if radius:
        shape.adjustments[0] = 0.12
    return shape


def text(slide, value, x, y, w, h, size=13, color=TEXT, bold=False,
         align=PP_ALIGN.LEFT, valign=MSO_ANCHOR.MIDDLE, margin=0.06,
         font=FONT, fit=True):
    box = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = box.text_frame
    tf.clear()
    tf.word_wrap = True
    tf.margin_left = Inches(margin)
    tf.margin_right = Inches(margin)
    tf.margin_top = Inches(margin)
    tf.margin_bottom = Inches(margin)
    tf.vertical_anchor = valign
    p = tf.paragraphs[0]
    p.alignment = align
    p.space_after = Pt(0)
    run = p.add_run()
    run.text = value
    run.font.name = font
    run.font.size = Pt(size)
    run.font.bold = bold
    run.font.color.rgb = rgb(color)
    if fit:
        try:
            tf.fit_text(font_family=font, max_size=size)
        except (TypeError, ValueError, OSError):
            pass
    return box


def bullet_list(slide, lines, x, y, w, h, size=13, color=TEXT, gap=0.12,
                bullet_color=CYAN):
    row_h = (h - gap * (len(lines) - 1)) / max(1, len(lines))
    for i, line in enumerate(lines):
        yy = y + i * (row_h + gap)
        dot = slide.shapes.add_shape(MSO_SHAPE.OVAL, Inches(x), Inches(yy + 0.15), Inches(0.09), Inches(0.09))
        dot.fill.solid(); dot.fill.fore_color.rgb = rgb(bullet_color); dot.line.fill.background()
        text(slide, line, x + 0.18, yy, w - 0.18, row_h, size=size, color=color, valign=MSO_ANCHOR.TOP)


def card_title(slide, title, x, y, w, accent=CYAN, subtitle=None):
    rect(slide, x, y, 0.08, 0.32, fill=accent, line=accent, radius=False, width=0)
    text(slide, title, x + 0.17, y - 0.015, w - 0.2, 0.30, size=16, color=WHITE, bold=True)
    if subtitle:
        text(slide, subtitle, x + 0.17, y + 0.32, w - 0.22, 0.35, size=11.5, color=MUTED, valign=MSO_ANCHOR.TOP)


def header(slide, number, title_text):
    badge = slide.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(0.56), Inches(0.36), Inches(0.52), Inches(0.42))
    badge.fill.solid(); badge.fill.fore_color.rgb = rgb(CYAN); badge.line.fill.background()
    text(slide, f"{number:02d}", 0.56, 0.36, 0.52, 0.42, size=14, color=NAVY, bold=True, align=PP_ALIGN.CENTER, margin=0)
    text(slide, title_text, 1.22, 0.31, 11.5, 0.52, size=26, color=WHITE, bold=True, margin=0.02)
    line = slide.shapes.add_shape(MSO_SHAPE.RECTANGLE, Inches(0.58), Inches(0.97), Inches(12.15), Inches(0.018))
    line.fill.solid(); line.fill.fore_color.rgb = rgb(BORDER); line.line.fill.background()
    text(slide, "Nhóm Sa Mạc | Lập Trình Di Động - Cảm Biến Chuyển Động", 0.6, 7.13, 12.1, 0.20,
         size=9.5, color=MUTED, align=PP_ALIGN.RIGHT, margin=0)


def new_content_slide(prs, number, title_text):
    slide = prs.slides.add_slide(prs.slide_layouts[6])
    set_bg(slide)
    header(slide, number, title_text)
    return slide


def add_image(slide, path, x, y, w, h):
    slide.shapes.add_picture(str(path), Inches(x), Inches(y), width=Inches(w), height=Inches(h))


def save_plot(fig, filename):
    path = ASSETS / filename
    fig.savefig(path, dpi=300, facecolor="#" + NAVY, bbox_inches="tight", pad_inches=0.08)
    plt.close(fig)
    return path


def make_cover_art():
    plt.rcParams.update({"font.family": "DejaVu Sans", "text.color": "#CBD5E1"})
    fig, ax = plt.subplots(figsize=(7.4, 5.7), facecolor="#" + NAVY)
    ax.set_facecolor("#" + NAVY)
    t = np.linspace(0, 8, 1200)
    base = 0.08*np.sin(t*2.2) + 0.04*np.sin(t*5.3)
    pulse = np.exp(-((t-2.1)/0.12)**2)*0.85 + np.exp(-((t-5.15)/0.14)**2)*0.72
    series = [(base+pulse, CYAN, "AX · gia tốc"),
              (0.62*np.sin(t*1.25+0.5)+0.08*np.sin(t*5), BLUE, "GYRO · xoay"),
              (0.45*np.sin(t*0.8+2.3), "8B5CF6", "AZ · trục dọc")]
    for i,(yy,c,label) in enumerate(series):
        off = (2-i)*1.35
        ax.plot(t, yy+off, color="#"+c, lw=2.5, alpha=.96)
        ax.fill_between(t, off, yy+off, color="#"+c, alpha=.08)
        ax.text(8.1, off, label, color="#"+c, fontsize=9, va="center")
    ax.set_xlim(0, 9.6); ax.set_ylim(-1.1, 4.25)
    ax.set_yticks([]); ax.set_xticks([0,2,4,6,8]); ax.set_xticklabels(["0","2","4","6","8 s"], color="#94A3B8", fontsize=9)
    ax.grid(axis="x", color="#334155", lw=.7, alpha=.7)
    for s in ax.spines.values(): s.set_visible(False)
    ax.set_title("MOTION TELEMATICS  /  LIVE SIGNAL", loc="left", color="#F8FAFC", fontsize=11, pad=16, fontweight="bold")
    return save_plot(fig, "cover_sensor_waves.png")


def make_axes_art():
    fig = plt.figure(figsize=(5.4, 4.3), facecolor="#"+NAVY)
    ax = fig.add_subplot(111, projection="3d", facecolor="#"+NAVY)
    ax.set_xlim(-1,1); ax.set_ylim(-1,1); ax.set_zlim(-1,1)
    ax.quiver(0,0,0, .85,0,0, color="#"+CYAN, linewidth=3, arrow_length_ratio=.14)
    ax.quiver(0,0,0, 0,.85,0, color="#"+BLUE, linewidth=3, arrow_length_ratio=.14)
    ax.quiver(0,0,0, 0,0,.85, color="#"+AMBER, linewidth=3, arrow_length_ratio=.14)
    ax.text(1,0,0,"X · tiến/lùi",color="#"+CYAN,fontsize=10)
    ax.text(0,1,0,"Y · ngang",color="#"+BLUE,fontsize=10)
    ax.text(0,0,1,"Z · đứng",color="#"+AMBER,fontsize=10)
    ax.text(-.45,-.25,-.15,"PHONE",color="#F8FAFC",fontsize=10,weight="bold")
    ax.set_axis_off(); ax.view_init(elev=22, azim=34)
    return save_plot(fig,"phone_axes_3d.png")


def make_debounce_chart():
    fig, ax = plt.subplots(figsize=(6.8,4.35), facecolor="#"+NAVY)
    ax.set_facecolor("#"+NAVY)
    t = np.linspace(0,4.2,800)
    signal = .65 + .06*np.sin(14*t)
    for center, amp in [(0.75,1.25),(1.25,1.48),(1.8,1.15)]:
        signal += amp*np.exp(-((t-center)/.075)**2)
    ax.axvspan(.72,3.22,color="#"+AMBER,alpha=.12,label="Cửa sổ khóa 2,5 s")
    ax.axhline(1.35,color="#"+RED,ls="--",lw=1.6,label="Ngưỡng minh họa")
    ax.plot(t,signal,color="#"+CYAN,lw=2.5,label="Tín hiệu mô phỏng")
    ax.scatter([.75],[signal[np.argmin(abs(t-.75))]],color="#"+AMBER,s=62,zorder=4,label="Sự kiện được ghi nhận")
    ax.set_xlabel("Thời gian (giây)",color="#CBD5E1"); ax.set_ylabel("Độ lớn tín hiệu (minh họa)",color="#CBD5E1")
    ax.tick_params(colors="#94A3B8"); ax.grid(color="#334155",alpha=.55)
    for s in ax.spines.values(): s.set_color("#334155")
    leg=ax.legend(facecolor="#1E293B",edgecolor="#334155",fontsize=8,loc="upper right")
    for tx in leg.get_texts(): tx.set_color("#CBD5E1")
    ax.set_title("Mô phỏng tín hiệu · ghi nhận một lần",loc="left",color="#F8FAFC",fontweight="bold",fontsize=11)
    fig.tight_layout()
    return save_plot(fig,"debounce_window.png")


def make_pipeline_art():
    fig, ax = plt.subplots(figsize=(12.3,2.6), facecolor="#"+NAVY)
    ax.set_facecolor("#"+NAVY); ax.set_xlim(0,12.3); ax.set_ylim(0,2.6); ax.axis("off")
    labels=[("01","CẢM BIẾN","Gia tốc · xoay",CYAN),("02","STREAM","sensors_plus",BLUE),
            ("03","XỬ LÝ","Lọc · debounce",AMBER),("04","NGƯỠNG","Cấu hình SQLite",CYAN),
            ("05","PHẢN HỒI","UI · rung · TTS",RED)]
    xs=[.08,2.55,5.02,7.49,9.96]
    for i,(num,title,sub,col) in enumerate(labels):
        box=FancyBboxPatch((xs[i],.52),2.05,1.42,boxstyle="round,pad=0.06,rounding_size=.14",facecolor="#1E293B",edgecolor="#"+col,linewidth=1.7)
        ax.add_patch(box); ax.text(xs[i]+.18,1.62,num,color="#"+col,fontsize=9,weight="bold")
        ax.text(xs[i]+.18,1.2,title,color="#F8FAFC",fontsize=11,weight="bold")
        ax.text(xs[i]+.18,.84,sub,color="#CBD5E1",fontsize=8.5)
        if i<4:
            ax.add_patch(FancyArrowPatch((xs[i]+2.08,1.23),(xs[i+1]-.08,1.23),arrowstyle="-|>",mutation_scale=14,color="#06B6D4",linewidth=1.5))
    return save_plot(fig,"processing_pipeline.png")


def add_transition(slide):
    xml = f'<p:transition {nsdecls("p")} spd="med"><p:fade/></p:transition>'
    node = parse_xml(xml)
    slide._element.insert(2, node)


def build():
    plt.rcParams["font.family"] = "DejaVu Sans"
    cover_art = make_cover_art()
    axes_art = make_axes_art()
    debounce_art = make_debounce_chart()
    pipeline_art = make_pipeline_art()

    prs = Presentation()
    prs.slide_width = Inches(13.333)
    prs.slide_height = Inches(7.5)

    # 1 — Hero cover
    s = prs.slides.add_slide(prs.slide_layouts[6]); set_bg(s)
    rect(s,0,0,.14,7.5,fill=CYAN,line=CYAN,radius=False,width=0)
    text(s,"BÁO CÁO TUẦN 9  •  LẬP TRÌNH DI ĐỘNG",.72,.58,6.5,.4,11,CYAN,True)
    text(s,"CẢM BIẾN\nCHUYỂN ĐỘNG",.68,1.25,6.35,1.48,34,WHITE,True,valign=MSO_ANCHOR.TOP,margin=0)
    text(s,"TRONG QUẢN LÝ ĐỘI XE",.72,2.84,6.25,.60,23,WHITE,True,margin=0)
    text(s,"Fleet & Motion Telematics trên nền tảng Flutter",.72,3.58,5.9,.56,17,TEXT,False,margin=0)
    rect(s,.72,4.62,5.65,.02,BORDER,BORDER,False,0)
    text(s,"NHÓM SA MẠC",.72,4.86,2.1,.3,11,CYAN,True,margin=0)
    text(s,"Lý Minh Khang  ·  Đỗ Huy An\nLê Phước Hoàng Lân",.72,5.26,5.6,.72,15,TEXT,False,valign=MSO_ANCHOR.TOP,margin=0)
    add_image(s,cover_art,6.85,1.03,6.1,4.95)
    text(s,"MOTION DATA  /  DRIVER SAFETY  /  FLEET OPS",7.15,6.22,5.55,.28,9.5,MUTED,True,align=PP_ALIGN.RIGHT,margin=0)

    # 2 — Problem / solution
    s=new_content_slide(prs,2,"Bài toán thực tế & giải pháp")
    rect(s,.62,1.28,5.88,5.42,CARD,"7F3438",True,1.3)
    card_title(s,"GPS truyền thống",.94,1.62,5.1,RED,"Định vị được phương tiện — chưa hiểu hành vi lái")
    bullet_list(s,["Biết xe đang ở đâu trên bản đồ.","Không đo trực tiếp phanh gấp, cua gắt hay rung chấn.","Khó nhận biết sớm sự cố nếu chỉ xem vị trí GPS."],.98,2.55,4.95,2.75,13,TEXT,.18,RED)
    rect(s,6.82,1.28,5.88,5.42,CARD,"155E75",True,1.3)
    card_title(s,"Telematics trên smartphone",7.14,1.62,5.1,CYAN,"Kết hợp cảm biến chuyển động với quản lý chuyến")
    bullet_list(s,["UserAccelerometer + Gyroscope theo dõi chuyển động.","Phân loại phanh gấp, cua gắt, va chạm theo ngưỡng.","Admin phân công chuyến; tài xế nhận tuyến và giám sát."],7.18,2.55,4.95,2.75,13,TEXT,.18,CYAN)
    text(s,"GPS trả lời “xe ở đâu?”  ·  Cảm biến trả lời “xe đang chuyển động ra sao?”",1.02,5.92,11.18,.38,13,WHITE,True,align=PP_ALIGN.CENTER)

    # 3 — Sensors
    s=new_content_slide(prs,3,"Cơ chế cảm biến chuyển động")
    rect(s,.62,1.30,6.1,2.34,CARD,BORDER); card_title(s,"01  UserAccelerometer",.92,1.56,5.5,CYAN,"userAccelerometerEventStream  ·  m/s²")
    bullet_list(s,["Gia tốc tuyến tính theo X, Y, Z; API user-accelerometer loại thành phần trọng lực.","Gia tốc ngang X–Y hỗ trợ nhận biết phanh gấp; độ lớn 3D dùng cho va chạm."],.97,2.25,5.35,1.12,12.5,TEXT,.08,CYAN)
    rect(s,.62,3.90,6.1,2.34,CARD,BORDER); card_title(s,"02  Gyroscope",.92,4.16,5.5,BLUE,"gyroscopeEventStream  ·  rad/s")
    bullet_list(s,["Đo tốc độ quay quanh ba trục của thiết bị.","Ứng dụng dùng giá trị lớn hơn giữa |Y| và |Z| để nhận diện cua gắt."],.97,4.85,5.35,1.05,12.5,TEXT,.08,BLUE)
    rect(s,7.02,1.3,5.68,4.94,CARD,BORDER)
    text(s,"HỆ TRỤC THAM CHIẾU ĐIỆN THOẠI",7.34,1.55,5.0,.34,12,WHITE,True,align=PP_ALIGN.CENTER)
    add_image(s,axes_art,7.6,1.96,4.45,3.92)
    text(s,"Hướng trục phụ thuộc cách gắn thiết bị trên xe.",7.32,5.82,5.0,.26,10.5,MUTED,False,align=PP_ALIGN.CENTER)

    # 4 — Metrics / thresholds
    s=new_content_slide(prs,4,"Mô hình toán học & ngưỡng nhận diện")
    rect(s,.62,1.26,12.08,1.23,"111C32",BORDER)
    text(s,"A₃D = √(x² + y² + z²)     ·     Aₕ = √(x² + y²)",.9,1.45,7.05,.36,18,CYAN,True,margin=0)
    text(s,"ω_turn = max(|gᵧ|, |g_z|)",8.12,1.45,4.12,.36,18,BLUE,True,margin=0)
    text(s,"Va chạm dùng gia tốc 3D; phanh dùng gia tốc ngang; cua gắt dùng trục quay trội.",.9,1.93,11.1,.28,11,MUTED,False,margin=0)
    cards=[("PHANH GẤP","Aₕ > 6.5 m/s²\n(và ≤ ngưỡng va chạm)","−5 điểm an toàn · rung + TTS",AMBER),
           ("CUA GẮT","ω_turn > 3.0 rad/s","−3 điểm an toàn · rung + TTS",BLUE),
           ("VA CHẠM / SOS","A₃D > 22.0 m/s²","−20 điểm · SOS đếm ngược 10 giây",RED)]
    for i,(title,threshold,desc,col) in enumerate(cards):
        x=.62+i*4.07
        rect(s,x,2.86,3.82,3.36,CARD,BORDER)
        rect(s,x,2.86,3.82,.1,col,col,False,0)
        text(s,title,x+.22,3.18,3.38,.42,16,WHITE,True)
        text(s,threshold,x+.22,3.85,3.36,.86,17,col,True,valign=MSO_ANCHOR.TOP)
        text(s,desc,x+.22,5.14,3.35,.68,12,TEXT,False,valign=MSO_ANCHOR.TOP)
    text(s,"Ngưỡng mặc định trong cấu hình ứng dụng; điểm trừ được kiểm chứng trong MotionSensorService.",.78,6.47,11.8,.25,10,MUTED,False,align=PP_ALIGN.CENTER)

    # 5 — Debounce
    s=new_content_slide(prs,5,"Lọc nhiễu & chống ghi nhận trùng")
    rect(s,.62,1.3,4.32,5.24,CARD,BORDER)
    card_title(s,"Vì sao cần debounce?",.94,1.62,3.75,AMBER,"Cảm biến phát mẫu liên tục khi xe đang chạy")
    bullet_list(s,["Một thao tác kéo dài có thể vượt ngưỡng ở nhiều mẫu liên tiếp.","Lọc thông thấp (α = 0.3) làm mượt các trục đo.","Mỗi loại sự kiện có mốc thời gian riêng; debounce 2,5 giây.","Phanh và cua còn cần duy trì ngưỡng tối thiểu 200 / 250 ms."],.98,2.42,3.65,3.18,12.5,TEXT,.12,AMBER)
    rect(s,5.22,1.3,7.48,5.24,CARD,BORDER)
    add_image(s,debounce_art,5.48,1.64,6.96,4.42)
    text(s,"Đồ thị mô phỏng để minh họa cửa sổ debounce — không phải dữ liệu đo thực tế.",5.52,6.12,6.85,.22,9.5,MUTED,False,align=PP_ALIGN.CENTER)

    # 6 — Pipeline
    s=new_content_slide(prs,6,"Luồng xử lý dữ liệu cảm biến")
    text(s,"Từ tín hiệu thiết bị đến phản hồi tức thời cho tài xế",.74,1.25,11.9,.38,14,TEXT,False,align=PP_ALIGN.CENTER)
    add_image(s,pipeline_art,.5,2.05,12.3,2.62)
    items=[("Đọc mẫu","Luồng accelerometer và gyroscope"),("Làm mượt","Lọc từng trục, tính đại lượng phù hợp"),("Phân loại","So ngưỡng, kiểm tra thời gian duy trì và debounce"),("Cảnh báo","Ưu tiên va chạm > phanh > cua; cảnh báo tạm thời")]
    for i,(t,d) in enumerate(items):
        x=.65+i*3.08
        rect(s,x,5.12,2.82,1.22,CARD,BORDER)
        text(s,t,x+.14,5.28,2.52,.26,13,CYAN,True,align=PP_ALIGN.CENTER)
        text(s,d,x+.14,5.62,2.52,.48,10.5,TEXT,False,align=PP_ALIGN.CENTER)

    # 7 — Admin config
    s=new_content_slide(prs,7,"Cấu hình động cho từng tài xế")
    rect(s,.62,1.28,5.16,4.95,CARD,BORDER)
    card_title(s,"Admin cấu hình",.94,1.58,4.5,CYAN,"Lưu theo driver_id trong bảng sensor_configs")
    bullet_list(s,["Ngưỡng phanh gấp, cua gắt và va chạm.","Bật/tắt cảnh báo giọng nói TTS.","Bật/tắt kích hoạt SOS tự động khi phát hiện va chạm.","Cấu hình được đọc khi tài xế bắt đầu chuyến đi."],.98,2.38,4.48,3.10,12.5,TEXT,.12,CYAN)
    rect(s,6.08,1.28,6.62,4.95,CARD,BORDER)
    card_title(s,"Ví dụ điều chỉnh ngưỡng phanh",6.4,1.58,5.92,AMBER,"Minh họa cấu hình vận hành — không phải cấu hình mặc định")
    # comparison rows
    for i,(label,val,note,col) in enumerate([
        ("Hàng dễ vỡ","5.0 m/s²","Nhạy hơn · cần đánh giá thực tế",AMBER),
        ("Xe du lịch","6.5 m/s²","Giá trị mặc định trong ứng dụng",CYAN)]):
        yy=2.47+i*1.18
        rect(s,6.4,yy,5.95,.93,"152238",BORDER)
        rect(s,6.4,yy,.08,.93,col,col,False,0)
        text(s,label,6.67,yy+.12,2.2,.29,14,WHITE,True)
        text(s,val,9.0,yy+.1,1.5,.32,16,col,True,align=PP_ALIGN.CENTER)
        text(s,note,6.68,yy+.51,5.3,.24,10.5,MUTED)
    text(s,"Ngưỡng cần hiệu chỉnh theo thiết bị, cách lắp và điều kiện đường.",6.45,5.19,5.8,.48,11,TEXT,False)

    # 8 — Role architecture
    s=new_content_slide(prs,8,"Kiến trúc nghiệp vụ & phân quyền")
    rect(s,.62,1.3,4.2,3.98,CARD,"155E75",True,1.2)
    card_title(s,"ADMIN",.94,1.62,3.5,CYAN,"Điều phối & quản trị đội xe")
    bullet_list(s,["Tạo chuyến, tuyến và giờ khởi hành.","Thiết lập cấu hình cảm biến theo tài xế.","Theo dõi trạng thái và điểm an toàn chuyến."],.98,2.45,3.48,2.25,12.5,TEXT,.15,CYAN)
    rect(s,8.5,1.3,4.2,3.98,CARD,"1D4ED8",True,1.2)
    card_title(s,"TÀI XẾ",.82+7.95,1.62,3.5,BLUE,"Thực hiện chuyến & theo dõi an toàn")
    bullet_list(s,["Nút bắt đầu khóa đến giờ khởi hành.","Bản đồ FlutterMap, GPS Geolocator và chỉ dẫn tuyến.","Theo dõi cảm biến trong suốt chuyến đi."],8.86,2.45,3.48,2.25,12.5,TEXT,.15,BLUE)
    # shared storage connector
    line=s.shapes.add_connector(MSO_CONNECTOR.STRAIGHT, Inches(4.82), Inches(3.35), Inches(8.5), Inches(3.35))
    line.line.color.rgb=rgb(CYAN); line.line.width=Pt(2)
    rect(s,4.95,5.63,3.2,.95,"111C32",CYAN,True,1.2)
    text(s,"SQLite  ·  users / sensor_configs / scheduled_trips",5.12,5.83,2.86,.52,11,WHITE,True,align=PP_ALIGN.CENTER)
    text(s,"Cấu hình cảm biến và lịch trình được lưu trong SQLite; lịch sử hoàn tất cập nhật bộ đếm và điểm an toàn.",.95,6.38,11.45,.34,11,MUTED,False,align=PP_ALIGN.CENTER)

    # 9 — Demo timeline
    s=new_content_slide(prs,9,"Kịch bản demo thực tế")
    yline=3.02
    line=s.shapes.add_shape(MSO_SHAPE.RECTANGLE, Inches(1.22), Inches(yline), Inches(10.9), Inches(.035))
    line.fill.solid(); line.fill.fore_color.rgb=rgb(BORDER); line.line.fill.background()
    steps=[("01","GIAO CHUYẾN","Admin phân công tài xế, tuyến và ngưỡng.",CYAN),
           ("02","BẮT ĐẦU","Kiểm tra giờ; đến hạn mở bản đồ và dẫn đường.",BLUE),
           ("03","KIỂM THỬ","Tạo chuyển động an toàn có kiểm soát; quan sát phanh/cua/SOS.",AMBER),
           ("04","ĐỐI SOÁT","Kết thúc chuyến; xem sự kiện và điểm an toàn.",RED)]
    for i,(num,title,desc,col) in enumerate(steps):
        x=.72+i*3.08
        circ=s.shapes.add_shape(MSO_SHAPE.OVAL, Inches(x+.85), Inches(2.60), Inches(.86), Inches(.86))
        circ.fill.solid(); circ.fill.fore_color.rgb=rgb(col); circ.line.color.rgb=rgb(NAVY); circ.line.width=Pt(3)
        text(s,num,x+.85,2.6,.86,.86,16,NAVY,True,align=PP_ALIGN.CENTER,margin=0)
        rect(s,x,3.82,2.58,1.75,CARD,BORDER)
        text(s,title,x+.13,4.02,2.32,.32,13,col,True,align=PP_ALIGN.CENTER)
        text(s,desc,x+.18,4.48,2.22,.82,11.5,TEXT,False,align=PP_ALIGN.CENTER,valign=MSO_ANCHOR.TOP)
    rect(s,.92,6.02,11.45,.47,"111C32",BORDER)
    text(s,"Demo cảm biến nên thực hiện trên thiết bị cố định, ở trạng thái an toàn — không thao tác điện thoại khi lái xe.",1.1,6.11,11.1,.27,10.5,AMBER,True,align=PP_ALIGN.CENTER)

    # 10 — Limitations / next steps / team
    s=new_content_slide(prs,10,"Hạn chế, hướng phát triển & phân công")
    rect(s,.62,1.27,5.88,2.48,CARD,"7F3438")
    card_title(s,"Hạn chế hiện tại",.92,1.53,5.25,RED)
    bullet_list(s,["Nhiễu phụ thuộc vị trí đặt và cách gắn điện thoại.","Chưa kết hợp vận tốc GPS để loại sự kiện khi xe đứng yên."],.97,2.02,5.05,1.35,11.5,TEXT,.08,RED)
    rect(s,6.82,1.27,5.88,2.48,CARD,"155E75")
    card_title(s,"Hướng phát triển",7.12,1.53,5.25,CYAN)
    bullet_list(s,["Đánh giá Kalman / bộ lọc thích nghi trên dữ liệu thực.","Kết hợp GPS và đồng bộ Cloud khi có hạ tầng."],7.17,2.02,5.05,1.35,11.5,TEXT,.08,CYAN)
    text(s,"PHÂN CÔNG NHÓM",.78,4.08,11.8,.34,14,WHITE,True,align=PP_ALIGN.CENTER)
    members=[("Lý Minh Khang","Điều phối · tích hợp"),("Đỗ Huy An","Cảm biến · cảnh báo"),("Lê Phước Hoàng Lân","Giao diện · kiểm thử")]
    for i,(name,role) in enumerate(members):
        x=.62+i*4.07
        rect(s,x,4.58,3.82,1.52,CARD,BORDER)
        circ=s.shapes.add_shape(MSO_SHAPE.OVAL, Inches(x+.2), Inches(4.91), Inches(.72), Inches(.72))
        circ.fill.solid(); circ.fill.fore_color.rgb=rgb([CYAN,BLUE,AMBER][i]); circ.line.fill.background()
        text(s,f"0{i+1}",x+.2,4.91,.72,.72,13,NAVY,True,align=PP_ALIGN.CENTER,margin=0)
        text(s,name,x+1.05,4.76,2.55,.38,13,WHITE,True)
        text(s,role,x+1.05,5.25,2.5,.35,11,MUTED)
    text(s,"CẢM ƠN  ·  CÂU HỎI & THẢO LUẬN",.82,6.48,11.7,.36,15,CYAN,True,align=PP_ALIGN.CENTER)

    for slide in prs.slides:
        add_transition(slide)
    prs.save(OUT)
    verify(OUT, 10)
    print(f"Created: {OUT}")
    print(f"Slides: {len(prs.slides)} | Assets: {ASSETS}")


def verify(path: Path, expected_slides: int):
    check = Presentation(path)
    if len(check.slides) != expected_slides:
        raise RuntimeError(f"Expected {expected_slides} slides, got {len(check.slides)}")
    sw, sh = check.slide_width, check.slide_height
    overflows=[]
    for si, slide in enumerate(check.slides, 1):
        for shape in slide.shapes:
            if shape.left < 0 or shape.top < 0 or shape.left + shape.width > sw + 1000 or shape.top + shape.height > sh + 1000:
                overflows.append((si, shape.name))
    if overflows:
        raise RuntimeError(f"Out-of-slide shapes detected: {overflows}")
    for slide in check.slides:
        if slide._element.find("{http://schemas.openxmlformats.org/presentationml/2006/main}transition") is None:
            raise RuntimeError("A slide is missing its transition element")
    print("Layout bounds and Fade transitions verified.")


if __name__ == "__main__":
    build()
