/*
 * Copyright 2025 BSC*
 * *Barcelona Supercomputing Center (BSC)
 * 
 * SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1
 * 
 * Licensed under the Solderpad Hardware License v 2.1 (the “License”); you
 * may not use this file except in compliance with the License, or, at your
 * option, the Apache License version 2.0. You may obtain a copy of the
 * License at
 * 
 * https://solderpad.org/licenses/SHL-2.1/
 * 
 * Unless required by applicable law or agreed to in writing, any work
 * distributed under the License is distributed on an “AS IS” BASIS, WITHOUT
 * WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the
 * License for the specific language governing permissions and limitations
 * under the License.
 */

`include "sargantana_typedef.svh"

module top_tile
    import drac_pkg::*, mmu_pkg::*, riscv_pkg::*;
    `ifdef VIDRIOL_DISABLE
    import sargantana_icache_pkg::*;
    `endif
#(
    parameter drac_pkg::drac_cfg_t DracCfg     = drac_pkg::DracDefaultConfig,

    // HPDC Memory Interface Parameters
    parameter type hpdcache_mem_addr_t = logic [DracCfg.MemAddrWidth-1:0],
    parameter type hpdcache_mem_id_t = logic [DracCfg.MemIDWidth-1:0],
    parameter type hpdcache_mem_data_t = logic [DracCfg.MemDataWidth-1:0],
    parameter type hpdcache_mem_be_t = logic [DracCfg.MemDataWidth/8-1:0],
    parameter type hpdcache_mem_req_t =
        `HPDCACHE_DECL_MEM_REQ_T(hpdcache_mem_addr_t, hpdcache_mem_id_t),
    parameter type hpdcache_mem_resp_r_t =
        `HPDCACHE_DECL_MEM_RESP_R_T(hpdcache_mem_id_t, hpdcache_mem_data_t),
    parameter type hpdcache_mem_req_w_t =
        `HPDCACHE_DECL_MEM_REQ_W_T(hpdcache_mem_data_t, hpdcache_mem_be_t),
    parameter type hpdcache_mem_resp_w_t =
        `HPDCACHE_DECL_MEM_RESP_W_T(hpdcache_mem_id_t),
    parameter type hpdcache_nline_t = logic [PHY_ADDR_SIZE-$clog2(DracCfg.DCacheLineWidth / 8)-1:0]
)(
    `ifdef INTEL_PHYSICAL_MEM_CTRL
    input wire [27:0] hduspsr_mem_ctrl,
    input wire [27:0] uhdusplr_mem_ctrl,
    `endif
//------------------------------------------------------------------------------------
// ORIGINAL INPUTS OF LAGARTO 
//------------------------------------------------------------------------------------
    input logic                 clk_i,
    input logic                 rstn_i,
    input logic                 soft_rstn_i,
    `ifdef INTEL_FSCAN_CTECH
    input logic                 fscan_rstbypen,//AK
    `endif // INTEL_FSCAN_CTECH
    input phy_addr_t            reset_addr_i,
    input logic [63:0]          core_id_i,
    `ifdef PITON_CINCORANCH
    input logic [1:0]           boot_main_id_i,
    `endif  // Custom for CincoRanch
    `ifdef EXTERNAL_HPM_EVENT_NUM
    input logic [`EXTERNAL_HPM_EVENT_NUM-1: 0]  external_hpm_i,
    `endif
 

//------------------------------------------------------------------------------------
// DEBUG RING SIGNALS INPUT
//------------------------------------------------------------------------------------    
    input logic    debug_contr_halt_req_i,
    input logic    debug_contr_resume_req_i,
    input logic    debug_contr_progbuf_req_i,
    input logic    debug_contr_halt_on_reset_i,

    input logic    debug_reg_rnm_read_en_i,
    input reg_t    debug_reg_rnm_read_reg_i,
    input logic    debug_reg_rf_en_i,
    input phreg_t  debug_reg_rf_preg_i,
    input logic    debug_reg_rf_we_i,
    input bus64_t  debug_reg_rf_wdata_i,

//------------------------------------------------------------------------------------
// I-CANCHE INPUT INTERFACE
//------------------------------------------------------------------------------------
    
    //- From L2
    input  logic                   io_mem_grant_valid,
    input  logic [511:0]           io_mem_grant_bits_data,
    input  logic [1:0]             io_mem_grant_bits_addr_beat,
    input  logic                   io_mem_grant_inval,
    `ifdef VIDRIOL_DISABLE
    input  logic [11:0]            io_mem_grant_inval_addr,
    `else
    input  logic[`ICACHE_PKG_NAME::FSTATUS_SIZE_IDX-1:0]  noc2decoder_icache_id_i,
    input  logic                                          noc2decoder_icache_noc_ack_i,
    input  `ICACHE_PKG_NAME::paddr_t                      io_mem_grant_inval_addr,
    `endif //VIDRIOL_DISABLE

//----------------------------------------------------------------------------------
// D-CACHE  INTERFACE
//----------------------------------------------------------------------------------

    //      dCache Read interface
    input  logic                          mem_req_read_ready_i,
    output logic                          mem_req_read_valid_o,
    output hpdcache_mem_req_t             mem_req_read_o,

    output logic                          mem_resp_read_ready_o,
    input  logic                          mem_resp_read_valid_i,
    input  hpdcache_mem_resp_r_t          mem_resp_read_i,

    //      dCache Write interface
    input  logic                          mem_req_write_ready_i,
    output logic                          mem_req_write_valid_o,
    output hpdcache_mem_req_t             mem_req_write_o,

    input  logic                          mem_req_write_data_ready_i,
    output logic                          mem_req_write_data_valid_o,
    output hpdcache_mem_req_w_t           mem_req_write_data_o,

    output logic                          mem_resp_write_ready_o,
    input  logic                          mem_resp_write_valid_i,
    input  hpdcache_mem_resp_w_t          mem_resp_write_i,

`ifdef HPDCACHE_OPENPITON
    //      Invalidation interface
    input  logic                          mem_inval_valid_i,
    input  hpdcache_nline_t               mem_inval_i,
    //      Zawrs reservation-lost level (WRS wakeup, from L1.5 adapter)
    input  logic                          rs_lost_i,
`endif

//-----------------------------------------------------------------------------------
// I-CACHE OUTPUT INTERFACE
//-----------------------------------------------------------------------------------

    //- To L2
    output logic                          io_mem_acquire_valid,
    output logic [PHY_ADDR_SIZE-1:0]      io_mem_acquire_bits_addr_block,
    `ifndef VIDRIOL_DISABLE
    output logic [`ICACHE_PKG_NAME::FSTATUS_SIZE_IDX-1:0]   io_mem_acquire_id,
    output logic                          io_mem_acquire_prefetch,
    `endif //not VIDRIOL_DISABLE

//-----------------------------------------------------------------------------------
// DEBUGGING MODULE SIGNALS
//-----------------------------------------------------------------------------------

    output logic   debug_contr_halt_ack_o,
    output logic   debug_contr_halted_o,
    output logic   debug_contr_resume_ack_o,
    output logic   debug_contr_running_o,
    output logic   debug_contr_progbuf_ack_o,
    output logic   debug_contr_parked_o,
    output logic   debug_contr_unavail_o,
    output logic   debug_contr_progbuf_xcpt_o,
    output logic   debug_contr_havereset_o,

    output phreg_t debug_reg_rnm_read_resp_o,
    output bus64_t debug_reg_rf_rdata_o,

    output visa_signals_t       visa_o,


//-----------------------------------------------------------------------------
// PMU INTERFACE
//-----------------------------------------------------------------------------
    input  logic                io_core_pmu_l2_hit_i        ,

//-----------------------------------------------------------------------------
// BOOTROM CONTROLER INTERFACE
//-----------------------------------------------------------------------------
    output phy_addr_t           brom_req_address_o  ,
    output logic                brom_req_valid_o    ,

`ifdef CONF_SARGANTANA_ENABLE_PCR
//-----------------------------------------------------------------------------
// PCR
//-----------------------------------------------------------------------------
    //PCR req inputs
    input  logic                pcr_req_ready_i,    // ready bit of the pcr

    //PCR resp inputs
    input  logic                pcr_resp_valid_i,   // ready bit of the pcr
    input  logic [63:0]         pcr_resp_data_i,    // read data from performance counter module
    input  logic [63:0]         pcr_resp_core_id_i, // core id of the tile that the date is sended

    //PCR outputs request
    output logic                pcr_req_valid_o,    // valid bit to make a pcr request
    output logic  [11:0]        pcr_req_addr_o,     // read/write address to performance counter module (up to 29 aux counters possible in riscv encoding.h)
    output logic  [63:0]        pcr_req_data_o,     // write data to performance counter module
    output logic  [2:0]         pcr_req_we_o,       // Cmd of the petition
    output logic  [63:0]        pcr_req_core_id_o,  // core id of the tile
`endif // CONF_SARGANTANA_ENABLE_PCR

`ifdef CONF_SARGANTANA_ENABLE_DYN_FPGA_MEM_LATENCY
    output logic [63:0]                     dyn_fpga_mem_latency_o,
`endif // CONF_SARGANTANA_ENABLE_DYN_FPGA_MEM_LATENCY

//-----------------------------------------------------------------------------
// INTERRUPTS
//-----------------------------------------------------------------------------
    input  logic                time_irq_i, // timer interrupt
    input  logic [1:0]          irq_i,      // external interrupt in
    input  logic                soft_irq_i, // software interrupt
    input  logic [63:0]         time_i     // time passed since the core is reset

);

// PPN Size is address size - set bits - offset bits
localparam int unsigned ICACHE_NUM_SETS = 64;
localparam int unsigned ICACHE_INDEX_SIZE = $clog2(ICACHE_NUM_SETS) + $clog2(ICACHELINE_SIZE/8);
localparam int unsigned ICACHE_PPN_SIZE = PHY_VIRT_MAX_ADDR_SIZE - ICACHE_INDEX_SIZE;
localparam int unsigned ICACHE_VPN_SIZE = PHY_VIRT_MAX_ADDR_SIZE - ICACHE_INDEX_SIZE;

// *** dCache ***
parameter HPDCACHE_NREQUESTERS = 2; // Core + PTW

// Build the HPDC core request and response types
localparam hpdcache_pkg::hpdcache_cfg_t HPDcacheCfg = sargBuildHPDCCfg(DracCfg);
`SARGANTANA_TYPEDEF_HPDC_REQ_RSP(HPDcacheCfg);

// Core-dCache Interface
logic          dcache_req_valid [HPDCACHE_NREQUESTERS];
logic          dcache_req_ready [HPDCACHE_NREQUESTERS];
hpdcache_req_t dcache_req       [HPDCACHE_NREQUESTERS];
logic          dcache_req_abort [HPDCACHE_NREQUESTERS];
hpdcache_tag_t dcache_req_tag   [HPDCACHE_NREQUESTERS];
hpdcache_pkg::hpdcache_pma_t dcache_req_pma   [HPDCACHE_NREQUESTERS];

logic           dcache_rsp_valid [HPDCACHE_NREQUESTERS];
hpdcache_rsp_t  dcache_rsp [HPDCACHE_NREQUESTERS];
logic wbuf_empty;

// iCache
logic                            icache_flush;
logic                            icache_req_valid;
logic                            icache_req_kill;
logic [ICACHE_INDEX_SIZE-1:0]    icache_req_idx;
logic [ICACHE_VPN_SIZE-1:0]      icache_req_vpn;




// To Core
logic                            icache_resp_ready;
logic                            icache_resp_valid;
logic [ICACHELINE_SIZE-1:0]      icache_resp_data;
logic                            icache_resp_xcpt;
exception_cause_t                icache_resp_xcpt_cause;
logic                            icache_resp_access_xcpt;
logic                            icache_resp_guest_xcpt;
logic [drac_pkg::PPN_SIZE-1:0]   icache_resp_guest_ppn;
logic                            icache_resp_guest_implicit;
logic [11:0]                     icache_resp_guest_pte_off;

logic                            nc_fetch_resp_valid;
logic [ICACHELINE_SIZE-1:0]      nc_fetch_resp_data;
logic                            nc_fetch_req_valid;
logic [PHY_VIRT_MAX_ADDR_SIZE-1:0] nc_fetch_req_addr;

logic                            icache_tlb_resp_miss;
logic                            icache_tlb_resp_ptw_v;
logic [drac_pkg::PPN_SIZE-1:0]   icache_tlb_resp_ppn;   // full PPN from the iTLB
logic [ICACHE_PPN_SIZE-1:0]      icache_tlb_resp_ppn_ic; // PPN at the I-cache width
assign icache_tlb_resp_ppn_ic = icache_tlb_resp_ppn[ICACHE_PPN_SIZE-1:0];
logic                            icache_tlb_resp_xcpt;
exception_cause_t                icache_tlb_resp_xcpt_cause;
logic                            icache_tlb_resp_access_fault;
logic                            icache_tlb_resp_guest_xcpt;
logic [drac_pkg::PPN_SIZE-1:0]   icache_tlb_resp_guest_ppn;
logic                            icache_tlb_resp_guest_implicit;
logic [11:0]                     icache_tlb_resp_guest_pte_off;

logic                            icache_tlb_req_valid;
logic [ICACHE_VPN_SIZE-1:0]      icache_tlb_req_vpn;

logic icache_en_translation;
logic icache_invalidate;
logic icache_nc_valid;
logic [ICACHELINE_SIZE-1:0]      icache_nc_data;
logic core_fetch_req_valid;
`ifdef VIDRIOL_DISABLE
logic icache_nc_busy; 
`endif // This signal is unused when the iCache is handling the nc_requests, instead of the nc_buffer.
//--PMU
pmu_interface_t pmu_interface;
assign pmu_interface.icache_req = icache_req_valid;
assign pmu_interface.icache_kill = icache_req_kill;
assign pmu_interface.icache_busy = ~icache_resp_ready;
assign pmu_interface.icache_miss_l2_hit = io_mem_grant_valid & (&io_mem_grant_bits_addr_beat) & io_core_pmu_l2_hit_i;
assign pmu_interface.itlb_stall = icache_tlb_resp_miss & ~icache_tlb_resp_ptw_v;

// Debug wires
debug_contr_in_t                debug_contr_in;
debug_reg_in_t                  debug_reg_in;
debug_contr_out_t               debug_contr_out;
debug_reg_out_t                 debug_reg_out;

// *** iCache prefetcher CSR configurability ***
logic[`ICACHE_PKG_NAME::CSR_PREFETCHER_BITS-1:0] csr_icache_pref_degree;

// *** Core Instance ***

sargantana_subtile #(
    .DracCfg(DracCfg),

    .MMU_REQUESTER_SID(0),
    .CORE_REQUESTER_SID(1),

    .ICACHELINE_SIZE(ICACHELINE_SIZE),
    .ICACHE_INDEX_SIZE(ICACHE_INDEX_SIZE),
    .ICACHE_PPN_SIZE(ICACHE_PPN_SIZE),
    .ICACHE_VPN_SIZE(ICACHE_VPN_SIZE),

    .hpdcache_req_t(hpdcache_req_t),
    .hpdcache_tag_t(hpdcache_tag_t),
    .hpdcache_rsp_t(hpdcache_rsp_t)
) subtile_inst (
    .clk_i(clk_i),
    .rstn_i(rstn_i),
    .soft_rstn_i(soft_rstn_i),
    .reset_addr_i(reset_addr_i),
    .core_id_i(core_id_i),

    // Chip-specific connections

    `ifdef INTEL_FSCAN_CTECH
    .fscan_rstbypen(fscan_rstbypen),//AK
    `endif // INTEL_FSCAN_CTECH
    `ifdef PITON_CINCORANCH
    .boot_main_id_i(boot_main_id_i),
    `endif  // Custom for CincoRanch
    `ifdef EXTERNAL_HPM_EVENT_NUM
    .external_hpm_i(external_hpm_i),
    `endif

    // iCache Interface

    .icache_flush_o(icache_flush),
    .icache_req_valid_o(core_fetch_req_valid),
    .icache_req_kill_o(icache_req_kill),
    .icache_req_idx_o(icache_req_idx),
    .icache_req_vpn_o(icache_req_vpn),

    // To Core
    .icache_resp_ready_i(icache_resp_ready `ifdef VIDRIOL_DISABLE & ~icache_nc_busy `endif),
    .icache_resp_valid_i(icache_resp_valid | icache_nc_valid),
    .icache_resp_data_i(icache_nc_valid ? icache_nc_data : icache_resp_data),
    .icache_resp_xcpt_i(icache_resp_xcpt),
    .icache_resp_access_xcpt_i(icache_resp_access_xcpt),
    .icache_resp_guest_xcpt_i(icache_resp_guest_xcpt),
    .icache_resp_guest_ppn_i(icache_resp_guest_ppn),
    .icache_resp_guest_implicit_i(icache_resp_guest_implicit),
    .icache_resp_guest_pte_off_i(icache_resp_guest_pte_off),

    .icache_tlb_resp_miss_o(icache_tlb_resp_miss),
    .icache_tlb_resp_ptw_v_o(icache_tlb_resp_ptw_v),
    .icache_tlb_resp_ppn_o(icache_tlb_resp_ppn),
    .icache_tlb_resp_guest_ppn_o(icache_tlb_resp_guest_ppn),
    .icache_tlb_resp_guest_implicit_o(icache_tlb_resp_guest_implicit),
    .icache_tlb_resp_guest_pte_off_o(icache_tlb_resp_guest_pte_off),
    .icache_tlb_resp_xcpt_o(icache_tlb_resp_xcpt),
    .icache_tlb_resp_access_fault_o(icache_tlb_resp_access_fault),
    .icache_tlb_resp_guest_xcpt_o(icache_tlb_resp_guest_xcpt),

    .icache_tlb_req_valid_i(icache_tlb_req_valid),
    .icache_tlb_req_vpn_i(icache_tlb_req_vpn),

    .icache_en_translation_o(icache_en_translation),

    // HPDCache interface
    .dcache_req_valid_o(dcache_req_valid),
    .dcache_req_ready_i(dcache_req_ready),
    .dcache_req_o(dcache_req),
    .dcache_req_abort_o(dcache_req_abort),
    .dcache_req_tag_o(dcache_req_tag),
    .dcache_req_pma_o(dcache_req_pma),

    .dcache_rsp_valid_i(dcache_rsp_valid),
    .dcache_rsp_i(dcache_rsp),
    .wbuf_empty_i(wbuf_empty),

    // Debug Module
    .visa_o(visa_o),
    .debug_contr_i(debug_contr_in),
    .debug_reg_i(debug_reg_in),

    .debug_contr_o(debug_contr_out),
    .debug_reg_o(debug_reg_out),

    // PMU Interface
    .pmu_interface_i(pmu_interface),

`ifdef CONF_SARGANTANA_ENABLE_PCR
    // PCR
    .pcr_req_ready_i(pcr_req_ready_i),    // ready bit of the pcr
    .pcr_resp_valid_i(pcr_resp_valid_i),   // ready bit of the pcr
    .pcr_resp_data_i(pcr_resp_data_i),    // read data from performance counter module
    .pcr_resp_core_id_i(pcr_resp_core_id_i), // core id of the tile that the date is sended
    .pcr_req_valid_o(pcr_req_valid_o),    // valid bit to make a pcr request
    .pcr_req_addr_o(pcr_req_addr_o),     // read/write address to performance counter module (up to 29 aux counters possible in riscv encoding.h)h
    .pcr_req_data_o(pcr_req_data_o),     // write data to performance counter module
    .pcr_req_we_o(pcr_req_we_o),       // Cmd of the petition
    .pcr_req_core_id_o(pcr_req_core_id_o),   // core id of the tile
`endif // CONF_SARGANTANA_ENABLE_PCR

`ifdef CONF_SARGANTANA_ENABLE_DYN_FPGA_MEM_LATENCY
    .dyn_fpga_mem_latency_o(dyn_fpga_mem_latency_o),
`endif // CONF_SARGANTANA_ENABLE_DYN_FPGA_MEM_LATENCY
`ifndef VIDRIOL_DISABLE
    .vidriol_degree_o(csr_icache_pref_degree),
`endif

    // Interrupts
    .time_irq_i(time_irq_i), // timer interrupt
    .irq_i(irq_i),      // external interrupt in
    .soft_irq_i(soft_irq_i),
    .time_i(time_i),     // time passed since the core is reset
`ifdef HPDCACHE_OPENPITON
    // Zawrs reservation-lost level (WRS wakeup)
    .rs_lost_i(rs_lost_i)
`else
    .rs_lost_i(1'b1)
`endif
);

// Debug donnections
assign debug_contr_in.halt_req      = debug_contr_halt_req_i;
assign debug_contr_in.resume_req    = debug_contr_resume_req_i;
assign debug_contr_in.progbuf_req   = debug_contr_progbuf_req_i;
assign debug_contr_in.halt_on_reset = debug_contr_halt_on_reset_i;

assign debug_reg_in.rnm_read_en     = debug_reg_rnm_read_en_i;
assign debug_reg_in.rnm_read_reg    = debug_reg_rnm_read_reg_i;
assign debug_reg_in.rf_en           = debug_reg_rf_en_i;
assign debug_reg_in.rf_preg         = debug_reg_rf_preg_i;
assign debug_reg_in.rf_we           = debug_reg_rf_we_i;
assign debug_reg_in.rf_wdata        = debug_reg_rf_wdata_i;

assign debug_contr_halt_ack_o       = debug_contr_out.halt_ack;
assign debug_contr_halted_o         = debug_contr_out.halted;
assign debug_contr_resume_ack_o     = debug_contr_out.resume_ack;
assign debug_contr_running_o        = debug_contr_out.running;
assign debug_contr_progbuf_ack_o    = debug_contr_out.progbuf_ack;
assign debug_contr_parked_o         = debug_contr_out.parked;
assign debug_contr_unavail_o        = debug_contr_out.unavail;
assign debug_contr_progbuf_xcpt_o   = debug_contr_out.progbuf_xcpt;
assign debug_contr_havereset_o      = debug_contr_out.havereset;

assign debug_reg_rnm_read_resp_o    = debug_reg_out.rnm_read_resp;
assign debug_reg_rf_rdata_o         = debug_reg_out.rf_rdata;

// *** iCache ***

`ifdef VIDRIOL_DISABLE
nc_icache_buffer #(
    .DRAC_CFG(DracCfg)
) nc_icache_bf (
    .clk_i,
    .rstn_i,

    .en_translation_i(icache_en_translation),
    .core_req_valid_i(core_fetch_req_valid),
    .core_req_addr_i({icache_req_vpn, icache_req_idx}),
    .core_req_invalidate_i(icache_flush),
    .core_req_kill_i(icache_req_kill),

    .core_rsp_nc_busy_o(icache_nc_busy),
    .core_rsp_valid_o(icache_nc_valid),
    .core_rsp_data_o(icache_nc_data),

    .icache_req_valid_o(icache_req_valid),

    .req_nc_valid_o(brom_req_valid_o),
    .req_nc_paddr_o(brom_req_address_o),

    .l2_grant_valid_i(io_mem_grant_valid & ~io_mem_grant_inval),
    .l2_resp_data_i(io_mem_grant_bits_data)
);

logic [ICACHE_INDEX_SIZE-1:0] vidriol_dis_idx_q;
logic [ICACHE_INDEX_SIZE-1:0] vidriol_dis_idx;
logic                         vidriol_dis_nomap;
logic                         vidriol_dis_nomap_q;
logic                         vidriol_dis_page_q;
logic                         vidriol_dis_resp_xcpt;

assign vidriol_dis_idx = icache_req_valid ? icache_req_idx : vidriol_dis_idx_q;
assign vidriol_dis_nomap = icache_tlb_resp_ptw_v & ~icache_tlb_resp_miss &
                        ~is_inside_mapped_sections(DracCfg, 64'({icache_tlb_resp_ppn, vidriol_dis_idx}));
assign vidriol_dis_resp_xcpt = icache_tlb_resp_xcpt | vidriol_dis_nomap;

always_ff @(posedge clk_i or negedge rstn_i) begin
    if (!rstn_i) begin
        vidriol_dis_idx_q   <= '0;
        vidriol_dis_nomap_q <= 1'b0;
        vidriol_dis_page_q  <= 1'b0;
    end else begin
        vidriol_dis_idx_q   <= vidriol_dis_idx;
        vidriol_dis_nomap_q <= vidriol_dis_nomap;
        vidriol_dis_page_q  <= icache_tlb_resp_xcpt;
    end
end

assign icache_resp_access_xcpt = icache_resp_xcpt & vidriol_dis_nomap_q & ~vidriol_dis_page_q;

// The legacy cache still carries guest PPNs at its physical PPN width.
logic [ICACHE_PPN_SIZE-1:0] legacy_icache_resp_guest_ppn;
assign icache_resp_guest_ppn = drac_pkg::PPN_SIZE'(legacy_icache_resp_guest_ppn);
// The legacy cache does not carry the implicit-access qualifier: such fetch guest faults
// report the fetch page's GPA in this configuration (sargantana#123).
assign icache_resp_guest_implicit = 1'b0;
assign icache_resp_guest_pte_off  = '0;

sargantana_top_icache # (
    .KILL_RESP          ( 1'b1          ),
    .LINES_256          ( 1'b0          ),

    .ICACHE_MEM_BLOCK   (ICACHELINE_SIZE/8),  // In Bytes
    .PADDR_SIZE         (PHY_ADDR_SIZE),
    .ADDR_SIZE          (PHY_VIRT_MAX_ADDR_SIZE),
    .IDX_BITS_SIZE      (12), // TODO: Where does this come from?
    .FETCH_WIDHT        (ICACHELINE_SIZE)
) icache (
    `ifdef INTEL_PHYSICAL_MEM_CTRL
    .hduspsr_mem_ctrl           (hduspsr_mem_ctrl),
    `endif
    .clk_i                      (clk_i),
    .rstn_i                     (rstn_i),
    .flush_i                    (icache_flush),

    .lagarto_ireq_valid_i       (icache_req_valid),
    .lagarto_ireq_kill_i        (icache_req_kill),
    .lagarto_ireq_idx_i         (icache_req_idx),
    .lagarto_ireq_vpn_i         (icache_req_vpn),

    .icache_resp_ready_o        (icache_resp_ready),
    .icache_resp_valid_o        (icache_resp_valid),
    .icache_resp_data_o         (icache_resp_data),
    .icache_resp_guest_ppn_o    (legacy_icache_resp_guest_ppn),
    .icache_resp_xcpt_o         (icache_resp_xcpt),
    .icache_resp_vaddr_o        ( /* unused */),
    .icache_resp_xcpt_g_o       (icache_resp_guest_xcpt),

    .mmu_tresp_miss_i           (icache_tlb_resp_miss),
    .mmu_tresp_ptw_v_i          (icache_tlb_resp_ptw_v),
    .mmu_tresp_ppn_i            (icache_tlb_resp_ppn_ic),
    .mmu_tresp_guest_ppn_i      (icache_tlb_resp_guest_ppn[ICACHE_PPN_SIZE-1:0]),
    .mmu_tresp_xcpt_i           (vidriol_dis_resp_xcpt),
    .mmu_tresp_xcpt_g_i         (icache_tlb_resp_guest_xcpt),

    .icache_treq_valid_o        (icache_tlb_req_valid),
    .icache_treq_vpn_o          (icache_tlb_req_vpn),

    .ifill_resp_valid_i         (io_mem_grant_valid),
    .ifill_resp_ack_i           (&io_mem_grant_bits_addr_beat),
    .ifill_resp_data_i          (io_mem_grant_bits_data),
    .ifill_resp_inv_valid_i     (io_mem_grant_inval),
    .ifill_resp_inv_paddr_i     (io_mem_grant_inval_addr),

    .icache_ifill_req_valid_o   (io_mem_acquire_valid),
    //.icache_ifill_req_way_o     (ifill_req.way),
    .icache_ifill_req_paddr_o   (io_mem_acquire_bits_addr_block),

    .imiss_time_pmu_o           (pmu_interface.icache_miss_time),
    .imiss_kill_pmu_o           (pmu_interface.icache_miss_kill)
);
// The legacy iCache does not carry the PTW access-fault qualifier: fetch-side PTW
// access faults are reported as instruction page faults in this configuration.
assign icache_resp_access_fault = 1'b0;
`else

// assign icache_nc_busy = '0; // This signal is unused when the iCache is handling the nc_requests, instead of the nc_buffer.

// Vidriol instruction cache

sargantana_vidriol_pkg::pma_t ipma;
logic addr_is_nc;
logic[PHY_VIRT_MAX_ADDR_SIZE-1:0] ipaddr;

`ICACHE_PKG_NAME::treq_t itlb_treq;
assign icache_tlb_req_valid  = itlb_treq.valid   ;
assign icache_tlb_req_vpn  = itlb_treq.xaddr[PHY_VIRT_MAX_ADDR_SIZE-1:ICACHE_INDEX_SIZE];

assign ipaddr = icache_en_translation ? {icache_tlb_resp_ppn_ic,{ICACHE_INDEX_SIZE{1'b0}}} : itlb_treq.xaddr[PHY_VIRT_MAX_ADDR_SIZE-1:0] ;
// Checker for address non-cacheable
assign addr_is_nc = is_inside_IO_sections(DracCfg, {{{64-drac_pkg::PHY_ADDR_SIZE}{1'b0}},ipaddr})
                  | range_check(DracCfg.InitBROMBase, DracCfg.InitBROMEnd, {{{64-PHY_ADDR_SIZE}{1'b0}},ipaddr})
                  | range_check(DracCfg.DebugProgramBufferBase, DracCfg.DebugProgramBufferEnd, {{{64-PHY_ADDR_SIZE}{1'b0}},ipaddr});

assign ipma.cacheable = ((~addr_is_nc) & icache_tlb_req_valid);

assign icache_req_valid = core_fetch_req_valid & icache_resp_ready; // top_tile signal
`ICACHE_PKG_NAME::dreq_t lagarto_ireq;
assign lagarto_ireq = '{
    valid : icache_req_valid                ,
    kill  : icache_req_kill                 ,
    flush : icache_flush                    ,
    xaddr : {{(riscv_pkg::XLEN-(ICACHE_VPN_SIZE+ICACHE_INDEX_SIZE)){'0}},icache_req_vpn,icache_req_idx}
};

`ICACHE_PKG_NAME::drsp_t icache_resp;

assign icache_resp_ready        = icache_resp.ready      ;
assign icache_resp_valid        = icache_resp.valid      ;
assign icache_resp_data         = icache_resp.data       ;
// assign imem_cpu_resp_addr       = icache_resp.xaddr[ADDR_SIZE-1:0]; // Apparently unused
assign icache_resp_xcpt         = icache_resp.xcpt_valid ;
assign icache_resp_xcpt_cause   = exception_cause_t'(icache_resp.xcpt_cause) ;
assign icache_resp_access_xcpt  = icache_resp_xcpt & (icache_resp_xcpt_cause == INSTR_ACCESS_FAULT);
// assign imem_cpu_resp_pma        = icache_resp.pma        ; // Not implemented yet
assign icache_nc_valid            = icache_resp.nc_resp    ;
// Hypervisor implementation
assign icache_resp_guest_ppn  = icache_resp.guest_ppn ;
assign icache_resp_guest_implicit = icache_resp.guest_implicit;
assign icache_resp_guest_pte_off  = icache_resp.guest_pte_off;
assign icache_resp_guest_xcpt = icache_resp.guest_xcpt_valid;

assign icache_nc_data           = {(ICACHELINE_SIZE/64){icache_resp_data[63:0]}}; // 64 bits is the size of the non-cacheable cache-line

// Full translated address: a PPN above the I-cache width must fault, not alias.
logic [drac_pkg::PPN_SIZE+ICACHE_INDEX_SIZE-1:0] icache_tlb_resp_paddr;
logic                              icache_tlb_resp_not_mapped;
assign icache_tlb_resp_paddr = {icache_tlb_resp_ppn, itlb_treq.xaddr[ICACHE_INDEX_SIZE-1:0]};
assign icache_tlb_resp_not_mapped = icache_tlb_resp_ptw_v & icache_tlb_req_valid & ~icache_tlb_resp_miss
                                  & ~is_inside_mapped_sections(DracCfg, 64'(icache_tlb_resp_paddr));

// The iTLB qualifies xcpt with access_fault when the walk stopped on a page-table
// read outside mapped memory, in any stage (sargantana#113 item 16).
assign icache_tlb_resp_xcpt_cause = icache_tlb_resp_xcpt       ? (icache_tlb_resp_access_fault ? INSTR_ACCESS_FAULT
                                                                                               : INSTR_PAGE_FAULT) :
                                    icache_tlb_resp_not_mapped ? INSTR_ACCESS_FAULT :
                                                                 exception_cause_t'(0);

`ICACHE_PKG_NAME::trsp_t itlb_tresp;
assign itlb_tresp = '{
    miss             : icache_tlb_resp_miss        ,
    ptw_v            : icache_tlb_resp_ptw_v   ,
    ppn              : icache_tlb_resp_ppn_ic  ,
    xcpt_valid       : icache_tlb_resp_xcpt | icache_tlb_resp_not_mapped ,
    xcpt_cause       : icache_tlb_resp_xcpt_cause,
    guest_ppn        : icache_tlb_resp_guest_ppn ,
    guest_implicit   : icache_tlb_resp_guest_implicit,
    guest_pte_off    : icache_tlb_resp_guest_pte_off,
    guest_xcpt_valid : icache_tlb_resp_guest_xcpt,
    guest_xcpt_cause : INSTR_GUEST_PAGE_FAULT,
    pma              : ipma
};

`ICACHE_PKG_NAME::inv_t inval;
assign inval = '{
    valid   : io_mem_grant_inval      ,
    paddr   : io_mem_grant_inval_addr
};

`ICACHE_PKG_NAME::frsp_t ifill_resp;
assign ifill_resp = '{
    valid   : io_mem_grant_valid              ,
    data    : io_mem_grant_bits_data          ,
    id      : noc2decoder_icache_id_i           ,
    noc_ack : noc2decoder_icache_noc_ack_i | brom_req_valid_o      ,
    inv     : inval
};

logic ifill_req_is_nc;
`ICACHE_PKG_NAME::freq_t ifill_req ;
assign io_mem_acquire_valid  = ifill_req.valid &~ ifill_req_is_nc      ;
assign io_mem_acquire_bits_addr_block  = ~ifill_req_is_nc ? ifill_req.paddr: '0 ;
assign io_mem_acquire_id     = ~ifill_req_is_nc ? ifill_req.id : '0 ;
assign io_mem_acquire_prefetch = '0;
assign ifill_req_is_nc  = ifill_req.nc_req      ;
logic[39:0] brom_req_address_d;
logic[39:0] brom_req_address_q;
assign brom_req_address_d   = ifill_req_is_nc ? ifill_req.paddr : '0;
always_ff @(posedge clk_i or negedge rstn_i) begin: ff_brom_req_addr
  if(!rstn_i)                   brom_req_address_q <= '0;
  else if(io_mem_acquire_valid) brom_req_address_q <= '0; 
  else                          brom_req_address_q <=  brom_req_valid_o ? brom_req_address_d : brom_req_address_q;
end
assign brom_req_address_o = brom_req_valid_o ? brom_req_address_d : brom_req_address_q ;
assign brom_req_valid_o   = ifill_req_is_nc & ifill_req.valid;

vidriol_icache_top #(
    // It is better not to change the values from the instantiation but from the instance_icache_pkg.sv so that they apply also to the structures if needed.
    // There should be as many instance_icache_pkg.sv as different instances of Vidriol, and specify all the changed parameters for each one on the instantiation.
    
    .ASSOCIATIVITY    ( `ICACHE_PKG_NAME::ASSOCIATIVITY    ),
    .CACHE_SIZE_KB    ( `ICACHE_PKG_NAME::CACHE_SIZE_KB    ),
    .FETCH_REQ_SIZE   ( `ICACHE_PKG_NAME::FETCH_REQ_SIZE   ),
    .FSTATUS_SIZE     ( `ICACHE_PKG_NAME::FSTATUS_SIZE     ), 
    .DEGREE           ( `ICACHE_PKG_NAME::DEGREE           ),
    .PB_ASSOCIATIVITY ( `ICACHE_PKG_NAME::PB_ASSOCIATIVITY ),
    .N_PB_DBLOCK      ( `ICACHE_PKG_NAME::N_PB_DBLOCK      ),
    .ITLB_CYCLE       ( 0                  ),
    .NC_LINE_WIDTH    ( 64                   ),
    .inv_t            ( `ICACHE_PKG_NAME::inv_t            ),
    .dreq_t           ( `ICACHE_PKG_NAME::dreq_t           ),
    .drsp_t           ( `ICACHE_PKG_NAME::drsp_t           ),
    .treq_t           ( `ICACHE_PKG_NAME::treq_t           ),
    .trsp_t           ( `ICACHE_PKG_NAME::trsp_t           ),
    .freq_t           ( `ICACHE_PKG_NAME::freq_t           ),
    .frsp_t           ( `ICACHE_PKG_NAME::frsp_t           ),
    .preq_t           ( `ICACHE_PKG_NAME::preq_t           ),
    .freq_status_t    ( `ICACHE_PKG_NAME::freq_status_t    )
) icache (
    .clk_i              ( clk_i         ),
    .rstn_i             ( rstn_i        ),                              
    .dreq_i             ( lagarto_ireq  ),  
    .dresp_o            ( icache_resp   ),          
    .tresp_i            ( itlb_tresp    ), 
    .treq_o             ( itlb_treq     ),                 
    .fresp_i            ( ifill_resp    ),
    .freq_o             ( ifill_req     ),
    .imiss_time_pmu_o   ( pmu_interface.icache_miss_time),
    .imiss_kill_pmu_o   ( pmu_interface.icache_miss_kill),
    .csr_degree_i       ( csr_icache_pref_degree) // Prefetcher deactivated
);
//assign hpm_event_icache_miss = (io_mem_acquire_valid & noc2decoder_icache_noc_ack_i);
//assign hpm_event_icache_imiss_kill = '0;

`endif // VIDRIOL_DISABLE

// WBUF time counter type size set to smallest counter that can hold the config value
typedef logic [$clog2(DracCfg.DCacheWBUFTh+1)-1:0] wbuf_timecnt_t;

function wbuf_timecnt_t trunc_wbuf_timecnt(input [31:0] val_in);
    trunc_wbuf_timecnt = val_in[$clog2(DracCfg.DCacheWBUFTh+1)-1:0];
endfunction

hpdcache #(
    .HPDcacheCfg          (HPDcacheCfg),
    .wbuf_timecnt_t       (wbuf_timecnt_t),
    .hpdcache_tag_t       (hpdcache_tag_t),
    .hpdcache_data_word_t (hpdcache_data_word_t),
    .hpdcache_data_be_t   (hpdcache_data_be_t),
    .hpdcache_req_offset_t(hpdcache_req_offset_t),
    .hpdcache_req_data_t  (hpdcache_req_data_t),
    .hpdcache_req_be_t    (hpdcache_req_be_t),
    .hpdcache_req_sid_t   (hpdcache_req_sid_t),
    .hpdcache_req_tid_t   (hpdcache_req_tid_t),
    .hpdcache_req_t       (hpdcache_req_t),
    .hpdcache_rsp_t       (hpdcache_rsp_t),
    .hpdcache_mem_addr_t  (hpdcache_mem_addr_t),
    .hpdcache_mem_id_t    (hpdcache_mem_id_t),
    .hpdcache_mem_data_t  (hpdcache_mem_data_t),
    .hpdcache_mem_be_t    (hpdcache_mem_be_t),
    .hpdcache_mem_req_t   (hpdcache_mem_req_t),
    .hpdcache_mem_req_w_t (hpdcache_mem_req_w_t),
    .hpdcache_mem_resp_r_t(hpdcache_mem_resp_r_t),
    .hpdcache_mem_resp_w_t(hpdcache_mem_resp_w_t),
    .hpdcache_nline_t     (hpdcache_nline_t)
) dcache (
    `ifdef INTEL_PHYSICAL_MEM_CTRL
    .uhdusplr_mem_ctrl (uhdusplr_mem_ctrl),
    `endif
    .clk_i(clk_i),
    .rst_ni(rstn_i),

    // Core interface
    .core_req_valid_i                  (dcache_req_valid),
    .core_req_ready_o                  (dcache_req_ready),
    .core_req_i                        (dcache_req),
    .core_req_abort_i                  (dcache_req_abort),
    .core_req_tag_i                    (dcache_req_tag),
    .core_req_pma_i                    (dcache_req_pma),

    .core_rsp_valid_o                  (dcache_rsp_valid),
    .core_rsp_o                        (dcache_rsp),

    // Read / Invalidation memory interface
    .mem_req_read_ready_i         (mem_req_read_ready_i),
    .mem_req_read_valid_o         (mem_req_read_valid_o),
    .mem_req_read_o               (mem_req_read_o),

    .mem_resp_read_ready_o        (mem_resp_read_ready_o),
    .mem_resp_read_valid_i        (mem_resp_read_valid_i),
    .mem_resp_read_i              (mem_resp_read_i),
  `ifdef HPDCACHE_OPENPITON
    // Invalidation interface
    .mem_resp_read_inval_i        (mem_inval_valid_i),
    .mem_resp_read_inval_nline_i  (mem_inval_i),
  `endif

    // dMem writeback interface
    .mem_req_write_ready_i        (mem_req_write_ready_i),
    .mem_req_write_valid_o        (mem_req_write_valid_o),
    .mem_req_write_o              (mem_req_write_o),

    .mem_req_write_data_ready_i   (mem_req_write_data_ready_i),
    .mem_req_write_data_valid_o   (mem_req_write_data_valid_o),
    .mem_req_write_data_o         (mem_req_write_data_o),

    .mem_resp_write_ready_o       (mem_resp_write_ready_o),
    .mem_resp_write_valid_i       (mem_resp_write_valid_i),
    .mem_resp_write_i             (mem_resp_write_i),

    // PMU events
    .evt_stall_o(pmu_interface.dcache_stall),
    .evt_stall_refill_o(pmu_interface.dcache_stall_refill),
    .evt_rtab_rollback_o(pmu_interface.dcache_rtab_rollback),
    .evt_req_on_hold_o(pmu_interface.dcache_req_onhold),
    .evt_prefetch_req_o(pmu_interface.dcache_prefetch_req),
    .evt_read_req_o(pmu_interface.dcache_read_req),
    .evt_write_req_o(pmu_interface.dcache_write_req),
    .evt_cmo_req_o(pmu_interface.dcache_cmo_req),
    .evt_uncached_req_o(pmu_interface.dcache_uncached_req),
    .evt_cache_read_miss_o(pmu_interface.dcache_miss_read_req),
    .evt_cache_write_miss_o(pmu_interface.dcache_miss_write_req),

    // Write buffer
    .wbuf_empty_o(wbuf_empty),
    .wbuf_flush_i(1'b0), // Unused

    // Config
    .cfg_enable_i                        (1'b1),
    .cfg_wbuf_inhibit_write_coalescing_i (DracCfg.DCacheCoalescing ? 1'b0 : 1'b1),
    .cfg_wbuf_threshold_i                (trunc_wbuf_timecnt(DracCfg.DCacheWBUFTh)),
    .cfg_wbuf_reset_timecnt_on_write_i   (1'b1),
    .cfg_wbuf_sequential_waw_i           (1'b0),
    .cfg_prefetch_updt_plru_i            (1'b1),
    .cfg_error_on_cacheable_amo_i        (1'b0), //Replicated amo mode
    .cfg_rtab_single_entry_i             (1'b0),
    .cfg_default_wb_i                    (1'b0)  // Disable writeback mode

);

endmodule
