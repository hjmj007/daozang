from pathlib import Path
from docx import Document
from docx.shared import Pt, Mm, RGBColor
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.enum.table import WD_TABLE_ALIGNMENT,WD_CELL_VERTICAL_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH,WD_TAB_ALIGNMENT
from docx.opc.constants import RELATIONSHIP_TYPE as RT
import re
root=Path(__file__).resolve().parents[1]
doc=Document()
sec=doc.sections[0]
sec.page_width=Mm(210); sec.page_height=Mm(297)
sec.left_margin=sec.right_margin=Mm(20)
sec.top_margin=Mm(21);sec.bottom_margin=Mm(20)
sec.header_distance=Mm(10);sec.footer_distance=Mm(10)
jade='16473F';red='A13726';ink='243B36';mute='50675F'
def node(k,**attr):
    a=OxmlElement('w:'+k)
    for name,x in attr.items():a.set(qn('w:'+name),str(x))
    return a
def font(r,sz=11.5,col=ink,b=False,east='微软雅黑'):
    r.font.name='Times New Roman';r.font.size=Pt(sz);r.font.color.rgb=RGBColor.from_string(col);r.bold=b
    r._element.get_or_add_rPr().rFonts.set(qn('w:eastAsia'),east)
    return r
for nm in ['Normal','Title','Heading 1','Heading 2','Caption','Header','Footer']:
    st=doc.styles[nm]
    st.font.name='Times New Roman'
    st.font.size=Pt(11.5);st.font.italic=False
    st._element.get_or_add_rPr().rFonts.set(qn('w:eastAsia'),'微软雅黑')
    for b in st.element.xpath('./w:pPr/w:pBdr'):b.getparent().remove(b)
    st.paragraph_format.space_before=Pt(0);st.paragraph_format.space_after=Pt(5)
def para(where=doc,style=None,before=0,after=5,lh=1.18,center=False):
    p=where.add_paragraph(style=style)
    pf=p.paragraph_format;pf.space_before=Pt(before);pf.space_after=Pt(after);pf.line_spacing=lh
    p.alignment=1 if center else 0
    p._p.get_or_add_pPr().append(node('snapToGrid',val='0'))
    return p
def rich(p,s,sz=11.5,col=ink):
    for k in re.split('(「[^」]*」)',s):
        if k:font(p.add_run(k),sz,jade if k.startswith('「') else col,k.startswith('「'))
    return p
def body(s,w=doc,sz=11.5,after=6):
    return rich(para(w,after=after),s,sz)
def sub(s,w=doc):
    p=para(w,'Heading 2',before=7,after=4);font(p.add_run(s),13,jade,True)
def note(s,w=doc):
    p=para(w,before=7,after=5);font(p.add_run('提示　'),10.5,red,True);rich(p,s,10.5,mute)
def pic(w,n,width,caption):
    loc=root/('reports' if n.startswith('android') or n in ('v','h') else 'manual/shots')/(n+'.png')
    p=para(w,after=3,lh=1.0,center=True);p.paragraph_format.keep_with_next=True
    shape=p.add_run().add_picture(str(loc),width=Mm(width));shape._inline.docPr.set('descr',caption)
    font(para(w,'Caption',after=5,center=True).add_run(caption),9.5,mute)
def grid(rows,widths):
    t=doc.add_table(rows=rows,cols=len(widths));t.alignment=WD_TABLE_ALIGNMENT.CENTER;t.autofit=False
    for col,ww in zip(t.columns,widths):col.width=Mm(ww)
    props=t._tbl.tblPr;pad=node('tblCellMar');props.append(pad)
    for k in ['top','left','bottom','right']:pad.append(node(k,w='0',type='dxa'))
    for row in t.rows:
        for cell,ww in zip(row.cells,widths):
            cell.width=Mm(ww);cell.vertical_alignment=WD_CELL_VERTICAL_ALIGNMENT.TOP
            p=cell.paragraphs[0]._p;p.getparent().remove(p)
    return t
def side(n,caption,width=74):
    t=grid(1,[width,8,162-width]);left,gap,right=t.rows[0].cells
    gap.add_paragraph();pic(left,n,width-.5,caption)
    return right
def tab(rows,widths):
    t=grid(len(rows),widths)
    pad=t._tbl.tblPr.find(qn('w:tblCellMar'))
    for child in pad:child.set(qn('w:w'),'95')
    for i,row in enumerate(rows):
        if not i:t.rows[0]._tr.get_or_add_trPr().append(node('tblHeader'))
        for j,s in enumerate(row):
            c=t.cell(i,j);c._tc.get_or_add_tcPr().append(node('shd',fill=jade if not i else ('F1F4EF' if i%2 else 'F9F7F1')))
            font(para(c,after=0).add_run(s),10.5,ink if i else 'FFFFFF',not i or j==0)
def steps(items,w=doc):
    nums=doc.part.numbering_part.element
    aid=max(int(x.get(qn('w:abstractNumId'))) for x in nums.findall(qn('w:abstractNum')))+1
    a=node('abstractNum',abstractNumId=aid);level=node('lvl',ilvl='0')
    for x in [node('start',val='1'),node('numFmt',val='decimal'),node('lvlText',val='%1.'),node('lvlJc',val='left')]:level.append(x)
    pp=node('pPr');pp.append(node('ind',left=385,hanging=385));tabs=node('tabs');tabs.append(node('tab',val='num',pos='385'));pp.append(tabs);level.append(pp)
    props=node('rPr');props.append(node('b'));props.append(node('color',val=red));level.append(props)
    a.append(level);nums.insert(0,a);num=nums.add_num(aid)
    for s in items:
        p=body(s,w,after=7);p.paragraph_format.left_indent=Pt(19.25);p.paragraph_format.first_line_indent=Pt(-19.25)
        n=p._p.get_or_add_pPr().get_or_add_numPr();n.get_or_add_ilvl().val=0;n.get_or_add_numId().val=num.numId
def mark(p,i):
    p._p.append(node('bookmarkStart',id=i,name='guide'+str(i)))
def end(p,i):p._p.append(node('bookmarkEnd',id=i))
def jump(p,i,text):
    link=node('hyperlink',anchor='guide'+str(i));r=font(p.add_run(text),11,jade,True)
    link.append(r._r);p._p.append(link)
def title(i,name,lead):
    p=para(style='Heading 1',after=6);p.paragraph_format.page_break_before=True;mark(p,i)
    font(p.add_run(name),21,jade,True);end(p,i)
    rich(para(after=13),lead,11.5,mute)
header=sec.header.paragraphs[0];header.paragraph_format.tab_stops.add_tab_stop(Mm(169),WD_TAB_ALIGNMENT.RIGHT)
font(header.add_run('道 藏 书 阁'),10,jade,True);font(header.add_run('\t图解使用手册     0.1.0'),9.5,mute)
footer=sec.footer.paragraphs[0];footer.paragraph_format.tab_stops.add_tab_stop(Mm(169),WD_TAB_ALIGNMENT.RIGHT)
font(footer.add_run('Windows  电脑版　　安卓手机版'),9,mute);font(footer.add_run('\t'),10,mute)
footer._p.append(node('fldSimple',instr=' PAGE '))
doc.core_properties.title='道藏书阁图解使用手册'
doc.core_properties.author='道藏书阁'
doc.core_properties.subject='Windows 和安卓 0.1.0 试用版'
p=para(style='Title',after=3);font(p.add_run('道藏书阁'),30,jade,True,'宋体');font(p.add_run('   图解使用手册'),18,ink,True)
font(para(after=11).add_run('试用版 0.1.0　　Windows 与安卓　　离线阅读，无需注册'),11,red)
pic(doc,'desktop',157,'电脑端首页。上方是五个功能入口，下面是按原资料排列的九个文件夹。')
sub('第一次使用，先试着找到一句经文')
steps(['在首页选择「检索经文」，保留「全文」和「全部文件夹」。','输入“无为”并点「检索」。点第一条《南华真经义海纂微》，正文会标出命中的字词。','点阅读页底部的「书签」。以后在「书斋」中选择「书签」，点这条记录就能返回原处。'])
note('还没安装软件？请先看第 2 页。要按已知书名找书，请看第 3 页。')
title(2,'安装与功能索引','确定设备后，选下面一种安装方式即可。安装完成后，断网也能打开全部经文。')
sub('Windows 64 位电脑')
body('安装版请双击 Daozang-Setup.exe，点「安装」。完成后点「关闭」，从桌面的“道藏书阁”快捷方式启动。安装在当前用户目录，无需另装经文包。')
body('便携版请先将 Daozang-Windows-x64.zip 完整解压，再运行 Daozang.exe。请将 data 文件夹、程序和同目录的 DLL 文件放在一起。')
sub('安卓 7.0 及以上手机')
body('将 Daozang-Android-test.apk 保存到手机，在文件管理器中点开并按系统提示安装。请预留约 1 GB 空间。首次启动要解包书库，看到九个文件夹后就可以开始使用。')
note('Windows 试用版未做发行签名，安卓包使用测试签名。请核对来源，保留系统安全防护。AAB 文件供发布测试，手机安装请选 APK。')
sub('按任务查阅')
for i,s in enumerate(['从原目录找到《冲虚至德真经》','按经名、原句或多个词检索','查看命中上下文与《中华道藏》著录','调整简繁、字号、间距和夜间模式','滑动、点按、键盘翻页与续读','收藏、加书签、划线与写笔记','从书斋找回或移除个人记录','预览版式并保存整部 PDF','保存原文 TXT，辨认文件编码','常见问题、个人数据与备份'],3):
    p=para(after=3);p.paragraph_format.tab_stops.add_tab_stop(Mm(165),WD_TAB_ALIGNMENT.RIGHT)
    jump(p,i,s);font(p.add_run('\t%02d'%i),11,red,True)
title(3,'按原目录找书','知道经文在哪个文件夹时，先进入该文件夹，再用文件名筛选。这里以《冲虚至德真经》为例。')
pic(doc,'filter',155,'电脑端的文件名筛选。结果保留部类、经名、朝代和作者等原文件名信息。')
steps(['点「藏书」，打开“01正统道藏洞神部-369部”。手机端的「藏书」在屏幕下方，宽屏电脑在窗口上方。','在文件名筛选框中输入“冲虚至德真经”。输入后列表会自动缩小，清空输入框即可恢复。','选择“正统道藏洞神部本文类-冲虚至德真经-周-列御寇.txt”。核对书名下方的“第十五册”和“15-001”，再开始阅读。'])
sub('换一个文件夹')
body('点文件夹名称左侧的返回箭头回到根目录。宽屏电脑也可直接点左栏中的另一部类。若只记得经名，不确定在哪一部，请用下一页的「检索」。')
note('根目录名称沿用原资料的“1689部”。本版实际载入 1,682 个 TXT 文件，文件数与作品部数不能直接画等号。')

title(4,'按经名或正文检索','记得书名就选「经名」，只记得一句话就选「全文」。不知道经文属于哪一部时，保留「全部文件夹」。')
w=side('android-search','安卓实测。上方是检索条件，每条结果右侧显示命中次数。',73)
sub('试着搜“无为”',w)
steps(['进入「检索」，选「全文」。点文件夹下拉框可缩小范围。','输入“无为”后点输入框右侧的「检索」。电脑也可按回车。','结果顶部显示命中文件数和总次数。点任意一条，直接进入对应经文。'],w)
sub('怎样读懂数字',w)
body('本版全藏搜“无为”，共有 821 个文件、15,363 处命中。第一条右侧的“584 处”只属于这一个文件。',w)
sub('组合多个关键词',w)
body('输入“自然 清静”，两词中间留空格。结果须在同一文件内同时出现两个词，允许出现在不同段落。',w)
note('修改关键词或切换范围后，重新点「检索」。尚未检索时，也可点输入框下方的示例词直接试搜。',w)
sub('想找连续原句，关键词之间不要加空格')
body('输入“道常无为”可查连续字词。检索会忽略标点，并兼容简繁和部分异体字。要找“无为”本身，直接输入这两个字即可。')
title(5,'跳到原句，核对目录出处','结果摘要便于快速筛选。需要引用原文时，请打开经文核对字形、标点、版本和上下文。')
w=side('hit','检索结果中的第二处命中。金色底纹标出关键词。',74)
sub('在一部经文内逐处查看',w)
steps(['点全文检索结果，阅读页会跳到首处命中。书名下的“命中 2 / 584”表示正查看第 2 处。','点向下箭头看下一处，向上箭头看上一处。同一页可能有多处高亮。','点箭头旁的“×”清除高亮。点书名左边的返回箭头，可回到检索列表。'],w)
sub('认清两组数字',w)
body('上方的数字表示命中顺序。正文下方、进度条旁的数字才是当前页与总页数。清除高亮后，正文区域会变大，页码可能改变。',w)
note('用「经名」查找时，打开的是该经文开头。要在正文中逐处跳转，请改用「全文」。',w)
sub('《中华道藏》的编号怎么看')
body('以《冲虚至德真经》为例，书名下面的朱色文字给出“第十五册”“四子真经”和“15-001”。它们分别对应册次、目录分类和条目编号。编号不是阅读页码。')
body('本版有 865 个文件通过精确匹配。未显示著录时，可能是题名不同、同名条目较多或卷首尚未确认，仍可正常阅读与导出。')
title(6,'把字号和排版调到顺眼','点正文中间，或点书名右侧的大小字图标，打开「阅读设置」。选项会立即生效，调好后点「完成」。')
w=side('settings','阅读设置面板。图中选择了繁体和竖排。',75)
sub('字形与方向可以分开选',w)
body('「简体」便于日常阅读，「繁体」用于转换显示，「原文」按源文件中的字形显示。原文可能简繁混用。',w)
body('「横排」从左向右读，读完一行再往下。「竖排」从上向下读，读完一列再向左。',w)
sub('三个滑块分别调什么',w)
body('「字号」控制单个字的大小。当前可调范围为 15 至 36。',w)
body('「行距」调整横排的行间距离或竖排的列间距离，范围为 1.3 至 2.5。',w)
body('「字距」调整相邻字之间的距离，范围为 0 至 6。',w)
note('想回到初始观感，可选简体横排，把字号调到 21、行距调到 1.85 附近、字距调到 1。行距数值显示到小数点后一位。',w)
sub('夜间模式随时切换')
body('点屏幕右上角的月亮，或阅读页底部的「夜间」，即可切换到深色纸面。再点太阳或「日间」恢复。夜间模式不会把导出的 PDF 变成深色底。')
title(7,'翻页、跳页与续读','手机翻页方向跟随排版自动改变。换成竖排后，下一页按钮也会从右侧换到左侧。')
t=grid(1,[81,8,81]);a,g,b=t.rows[0].cells;g.add_paragraph()
pic(a,'phone',65,'横排下一页　左滑，或点正文右侧。')
pic(b,'vertical',65,'竖排下一页　右滑，或点正文左侧。')
body('上一页的操作与下一页相反。点正文中间打开阅读设置。拖动正文下方的圆点可快速跳页，松开后查看进度条旁的页码。')
sub('电脑键盘与触控板')
body('Page Down 始终到下一页，Page Up 始终到上一页。横排用向右键进到下一页，竖排用向左键。也可用鼠标点进度条两端的箭头。')
sub('下次从哪里继续')
body('首页出现「续读」后，点击即可继续阅读。要回到指定经文，请打开「书斋」中的「阅读历史」。更改字号、方向或窗口大小会重新分页，请按原句核对位置。')
title(8,'收藏、书签、划线与笔记','想常读一部经文就收藏，想回到特定位置就加书签。需要标记一句话或留下心得时，请长按原句。')
w=side('note','原句批注窗口。先看选中了哪一句，再输入笔记。',73)
sub('收藏整部经文',w)
body('在阅读页下方点「收藏」，按钮变为「已收藏」。再次点它可取消收藏。',w)
sub('给当前页加书签',w)
body('点「书签」，看到「已加签」即添加成功。同一部经文可在多页加签。再点「已加签」可移除此处书签。',w)
sub('标出一句话',w)
steps(['手机长按目标文字，电脑按住鼠标左键。也可点底部「批注」打开当前阅读位置。','核对「原句批注」里显示的片段。如选错，点「取消」再长按。','点「划线」即返回正文。要移除划线，再次长按同一句并点「取消划线」。'],w)
sub('写下心得，或修改已有笔记')
body('在「原句批注」的文字框输入内容，点「保存笔记」。再次长按同一段文字，可修改并重新保存。若既要划线又要记笔记，先完成划线，再打开批注窗口写笔记。')
note('输入后请先点「保存笔记」。点「划线」或「取消」会关闭窗口，尚未保存的文字不会记入书斋。')
title(9,'在书斋找回个人记录','电脑点顶部的「书斋」，手机点底部最右侧的「书斋」。先选记录类型，再点经名或内容返回正文。')
w=side('study','书斋中的笔记。点文字返回原句，点垃圾桶进入移除确认。',72)
sub('五个入口怎样选',w)
body('「阅读历史」列出读过的经文，并显示最近阅读位置的文字片段。点一条即可续读。',w)
body('「收藏」集中显示常读经文。再次打开时，优先回到上次阅读位置。',w)
body('「书签」记录加签时的页首位置。多次加签时，按文字片段区分。',w)
body('「划线」列出标过的句子。点记录可回到相应原文。',w)
body('「笔记」显示自己写下的内容。点开后长按原句，可再次编辑。',w)
sub('安全移除记录',w)
body('点记录右侧的垃圾桶。核对弹窗中的类型，再点「移除」。点「取消」可保留原记录。',w)
note('移除书斋记录不会删除经文。删除历史可能影响续读；重要笔记请先另行备份。'.replace('；','，'),w)
sub('换了设备，为什么书斋是空的？')
body('书斋只保存在当前设备。电脑上的收藏和批注不会自动出现在手机上。导出经文也不包含这些个人记录。Windows 备份位置见第 12 页。')
title(10,'生成适合打印的 PDF','先打开经文，点书名右侧的下载图标或导航栏的「导出」。选择「PDF 排版」，再确定版式和字形。')
w=side('export','传统竖排与繁体正文预览。屏幕较小时，向上滑动查看保存按钮。',75)
sub('第一步　选版式',w)
body('「跟随阅读」参考当前横竖排、字号和间距，按纸张尺寸重新分页。',w)
body('「现代横排」适合普通 A4 打印。「传统竖排」从右向左排列，正文带双线边框。',w)
sub('第二步　选字形',w)
body('「随阅读字形」沿用当前阅读页的字形。也可单独选「简体」或「繁体」，不会改变阅读页设置。',w)
sub('第三步　核对并保存',w)
steps(['点「封面」核对经名，点「正文」核对文字方向。','点「生成并保存 PDF」。长篇经文需要一些时间，请等待保存窗口出现。','选择目标位置，核对文件名后确认保存。完成后打开 PDF 查看首尾页。'],w)
note('预览只展示局部版式。保存时包含封面和整部经文，不能用「封面」或「正文」按钮限定导出范围。',w)
sub('试做一份传统竖排本')
body('打开《冲虚至德真经》，依次选择「传统竖排」「繁体」「正文」。确认首列在右侧后保存。要另存一份横排本，请在保存窗口改名，避免覆盖。')
title(11,'保留原始 TXT 文件','校勘、摘录或自行整理时，选择「原文 TXT」。它保留原始文件名、字形、标点、换行和编码。')
w=side('txt','原文 TXT 预览。文件名可帮助区分同名经文的不同版本。',73)
sub('保存步骤',w)
steps(['打开要保存的经文，进入「导出」，选择「原文 TXT」。','检查预览中的篇名和下方的原文件名。向下滚动，点「保存原始 TXT」。','Windows 选择目标文件夹并点保存。安卓在系统文件选择器中选“下载”或其他目录，再点“保存”。','用文本编辑器打开文件，查看首行和末尾。预览只截取开头，保存的是整份原文。'],w)
sub('看见乱码时先切换编码',w)
body('请在文本编辑器中选择“以编码重新打开”，先试 GB18030。藏外的《老子说略》请选 UTF-16。',w)
note('若编辑器打开后整页乱码，先关闭文件，不要覆盖保存。切换阅读页的简繁设置不会更改 TXT 文件。',w)
sub('导出格式对照')
tab([['用途','选择','保存内容'],['打印或分享排版本','PDF 排版','重新分页的封面和正文'],['保留底本、校对字形','原文 TXT','与原始文件相同的字节']], [64,39,67])
title(12,'常见问题与数据备份','先按现象排查。涉及书斋记录时，先备份再处理，尤其不要直接清除安卓应用数据。')
tab([['遇到的情况','可以这样处理'],['点击阅读或导出没有经文','首次使用先从「藏书」或「检索」打开一部经文，再进入阅读或导出。'],['搜不到记得的句子','改选「全文」和「全部文件夹」，缩短关键词。若使用空格分词，确认每个词都出现在同一文件。'],['阅读页没有目录信息','自动关联要求题名和对应条目足够明确。缺少标注不影响阅读，也不等于该书没有收录。'],['翻页方向变了','检查是否切换为竖排。竖排向右滑看下一页，横排向左滑看下一页。'],['个别字显示方框或空白','切到「原文」对照。部分经文使用特殊造字编码，需要原配字库；切换简繁不能可靠还原。'.replace('；','，')],['导出后找不到文件','查看刚才在系统窗口选择的目录，按经名或扩展名查找。若取消过保存或空间不足，请重新导出。'],['保存按钮不在屏幕内','向上滑动导出页，或用鼠标滚轮向下浏览。等待生成完成后再选择目标文件夹。']],[53,117])
sub('Windows 电脑如何备份书斋')
steps(['先关闭道藏书阁，按 Win + R，在“运行”中输入 %LOCALAPPDATA%\\Daozang 并回车。','把 desk.sqlite 复制到独立备份目录，建议用日期命名文件夹。请保留原文件，不要直接编辑数据库。'])
sub('安卓手机如何保留重要笔记')
body('当前版本没有书斋同步或一键导出功能。卸载、清除应用数据或换机前，请将重要笔记另存到自己信任的位置，或截屏留存。')
note('本手册面向 0.1.0 试用版。插图来自安卓模拟器和同版本应用界面渲染，屏幕尺寸不同会影响换行、页码和控件位置。')

doc.save(root/'dist/道藏书阁图解使用手册.docx')
