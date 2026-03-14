import io
import logging
from datetime import datetime

# reportlab is now installed
from reportlab.lib.pagesizes import A4
from reportlab.lib import colors
from reportlab.platypus import SimpleDocTemplate, Paragraph, Table, TableStyle, Spacer, HRFlowable
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.lib.enums import TA_CENTER

logger = logging.getLogger("AgriScan.PdfService")

def generate_agriscan_report(analysis_data: dict) -> io.BytesIO:
    """
    Generates a professional PDF report for farmers and agronomists.
    Handles data from the analyze pipeline.
    """
    buffer = io.BytesIO()
    
    try:
        # Page configuration
        doc = SimpleDocTemplate(
            buffer, 
            pagesize=A4, 
            rightMargin=40, 
            leftMargin=40, 
            topMargin=40, 
            bottomMargin=40
        )
        styles = getSampleStyleSheet()
        
        # Custom styles (Professional & Clean)
        title_style = ParagraphStyle(
            name='CustomTitle', 
            parent=styles['Title'], 
            fontSize=22, 
            textColor=colors.HexColor('#1B5E20'),
            spaceAfter=15,
            alignment=TA_CENTER
        )
        
        h2_style = ParagraphStyle(
            name='CustomH2', 
            parent=styles['Heading2'], 
            fontSize=14,
            textColor=colors.HexColor('#2E7D32'),
            spaceBefore=12,
            spaceAfter=8,
            borderPadding=2
        )
        
        normal_style = styles['Normal']
        normal_style.fontSize = 10
        normal_style.leading = 14
        
        bold_style = ParagraphStyle(
            name='BoldStyle',
            parent=normal_style,
            fontName='Helvetica-Bold'
        )
        
        story = []
        
        # 1. Header Section (Removed emoji for font compatibility)
        story.append(Paragraph("AgriScan AI - Precision Agriculture Report", title_style))
        story.append(HRFlowable(width="100%", thickness=1.5, color=colors.HexColor('#1B5E20'), spaceAfter=15))
        
        farmer = analysis_data.get('farmer', 'Unknown')
        crop = analysis_data.get('crop', 'Unknown')
        # Use provided timestamp or current time
        ts_raw = analysis_data.get('timestamp', datetime.now().isoformat())
        try:
            timestamp = datetime.fromisoformat(ts_raw.split('.')[0]).strftime("%d %b %Y, %H:%M")
        except:
            timestamp = ts_raw
            
        gps = analysis_data.get('gps', {})
        lat = gps.get('lat', 'N/A')
        lon = gps.get('lon', 'N/A')
        
        data_info = [
            [Paragraph(f"<b>Farmer:</b> {farmer}", normal_style), Paragraph(f"<b>Crop:</b> {crop}", normal_style)],
            [Paragraph(f"<b>Location:</b> {lat}, {lon}", normal_style), Paragraph(f"<b>Report Date:</b> {timestamp}", normal_style)]
        ]
        
        info_table = Table(data_info, colWidths=[250, 250])
        info_table.setStyle(TableStyle([
            ('VALIGN', (0,0), (-1,-1), 'TOP'),
            ('BOTTOMPADDING', (0,0), (-1,-1), 10),
        ]))
        story.append(info_table)
        story.append(Spacer(1, 10))
        
        # 2. Leaf Health Analysis
        story.append(Paragraph("1. Leaf Health & Nutrition Status", h2_style))
        health = analysis_data.get('plant_health', {})
        score = health.get('health_score', 0)
        
        # Color matching logic
        if score > 75: score_color = colors.darkgreen
        elif score > 50: score_color = colors.orange
        else: score_color = colors.red
        
        health_summary = [
            ['Metric', 'Status', 'Observation'],
            [Paragraph('<b>Overall Health Score</b>', normal_style), f"{score}%", 'Based on Leaf Color Analysis'],
            ['Nitrogen (N)', health.get('nitrogen', 'Optimal'), 'Vigor and Greenness'],
            ['Phosphorus (P)', health.get('phosphorus', 'Optimal'), 'Root & Energy'],
            ['Potassium (K)', health.get('potassium', 'Optimal'), 'Water & Disease Resistance']
        ]
        
        h_table = Table(health_summary, colWidths=[150, 100, 250])
        h_table.setStyle(TableStyle([
            ('BACKGROUND', (0,0), (-1,0), colors.HexColor('#E8F5E9')),
            ('TEXTCOLOR', (0,0), (-1,0), colors.HexColor('#1B5E20')),
            ('FONTNAME', (0,0), (-1,0), 'Helvetica-Bold'),
            ('GRID', (0,0), (-1,-1), 0.5, colors.grey),
            ('ALIGN', (0,0), (-1,-1), 'LEFT'),
            ('VALIGN', (0,0), (-1,-1), 'MIDDLE'),
            ('LEFTPADDING', (0,0), (-1,-1), 10),
            ('BOTTOMPADDING', (0,0), (-1,-1), 8),
            ('TOPPADDING', (0,0), (-1,-1), 8),
            ('TEXTCOLOR', (1,1), (1,1), score_color),
        ]))
        story.append(h_table)
        
        # 3. Disease Detection
        story.append(Paragraph("2. Pest & Disease Assessment", h2_style))
        diseases = analysis_data.get('disease_detection', [])
        if diseases:
            for d in diseases:
                d_name = d.get('disease', 'Unknown Disease')
                conf = d.get('confidence', 0)
                severity = d.get('severity', 'Medium')
                treatment = d.get('treatment', 'Consult local experts.')
                
                # If treatment is a list, join it
                if isinstance(treatment, list):
                    treatment = ", ".join(treatment)
                
                story.append(Paragraph(f"<b>Detected:</b> {d_name} (Confidence: {conf}%)", bold_style))
                story.append(Paragraph(f"<b>Severity:</b> {severity}", normal_style))
                story.append(Paragraph(f"<b>Recommended Treatment:</b> {treatment}", normal_style))
                story.append(Spacer(1, 10))
        else:
            story.append(Paragraph("No significant pests or diseases detected by vision engine.", normal_style))
            
        # 4. Action Plan (Synchronized with recommendations)
        story.append(Paragraph("3. Agronomic Action Plan", h2_style))
        # Support both 'recommendations' and 'actions' keys
        recs_data = analysis_data.get('recommendations', {})
        actions = []
        if isinstance(recs_data, list):
            actions = recs_data
        elif isinstance(recs_data, dict):
            actions = recs_data.get('actions', recs_data.get('recommendations', []))
            
        if actions:
            for i, act in enumerate(actions):
                title = act.get('title', 'Recommendation')
                detail = act.get('detail', act.get('action', ''))
                timing = act.get('timing', 'Immediately')
                
                story.append(Paragraph(f"<b>Action {i+1}: {title}</b>", bold_style))
                story.append(Paragraph(f"<i>Details:</i> {detail}", normal_style))
                story.append(Paragraph(f"<i>Timing:</i> {timing}", normal_style))
                story.append(Spacer(1, 5))
        else:
            story.append(Paragraph("Maintain current crop management practices.", normal_style))

        # 5. Yield & Weather Context
        story.append(Paragraph("4. Yield Forecast & Weather Context", h2_style))
        y = analysis_data.get('yield_prediction', {})
        w = analysis_data.get('weather', {})
        
        y_text = f"<b>Predicted Yield:</b> {y.get('predicted_yield', 0)} {y.get('unit', 'Tons/Ha')} | <b>Potential Loss Risk:</b> {y.get('potential_loss_pct', 0)}%"
        w_text = f"<b>Field Weather:</b> {w.get('temp_c', 'N/A')}°C, {w.get('humidity_pct', 'N/A')}% Humidity ({w.get('condition', 'N/A')})"
        
        story.append(Paragraph(y_text, normal_style))
        story.append(Paragraph(w_text, normal_style))

        # Footer
        story.append(Spacer(1, 40))
        story.append(HRFlowable(width="100%", thickness=0.5, color=colors.grey))
        footer_style = ParagraphStyle(name='Footer', parent=normal_style, fontSize=8, textColor=colors.grey, alignment=TA_CENTER)
        story.append(Paragraph("This report is generated by AI model. Please verify with a local agronomist before heavy input application.", footer_style))
        story.append(Paragraph("© 2026 AgriScan AI Systems", footer_style))

        doc.build(story)
        
    except Exception as e:
        logger.error(f"PDF generation failed: {e}")
        # Build recovery error PDF
        buffer.seek(0) # Clear
        buffer.truncate()
        doc = SimpleDocTemplate(buffer, pagesize=A4)
        doc.build([Paragraph(f"Error generating PDF report: {str(e)}", getSampleStyleSheet()['Normal'])])
        
    buffer.seek(0)
    return buffer
